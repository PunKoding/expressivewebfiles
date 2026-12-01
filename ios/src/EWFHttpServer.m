#import "EWFHttpServer.h"
#import "EWFStats.h"
#import "EWFFileOps.h"
#import "EWFPhotoBridge.h"
#import "EWFZipper.h"
#import "EWFWebUi.h"
#import "EWFLocalDns.h"
#import "EWFThemeEngine.h"

#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <unistd.h>
#include <signal.h>

@interface EWFHttpServer () {
    int _listenFd;
    volatile BOOL _running;
    uint16_t _boundPort;
    dispatch_queue_t _connQueue;
    dispatch_source_t _statsTimer;
    NSMutableDictionary<NSString *, NSString *> *_uploadSessions;
}
@end

@implementation EWFHttpServer

+ (instancetype)shared {
    static EWFHttpServer *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [EWFHttpServer new];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        signal(SIGPIPE, SIG_IGN);
        _listenFd = -1;
        _connQueue = dispatch_queue_create("com.fotospixel.ewf.http", DISPATCH_QUEUE_CONCURRENT);
        _uploadSessions = [NSMutableDictionary dictionary];
    }
    return self;
}

- (BOOL)isRunning { return _running; }
- (uint16_t)boundPort { return _boundPort; }

- (int)bindSocketOnPort:(uint16_t)port {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    int yes = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons(port);
    addr.sin_addr.s_addr = htonl(INADDR_ANY);

    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0 || listen(fd, 64) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

- (BOOL)startOnPreferredPort:(uint16_t)port {
    if (_running) return YES;

    int fd = [self bindSocketOnPort:port];
    uint16_t actual = port;
    if (fd < 0 && port != 8080) {
        fd = [self bindSocketOnPort:8080];
        actual = 8080;
    }
    if (fd < 0) {
        fd = [self bindSocketOnPort:0];
        if (fd >= 0) {
            struct sockaddr_in sin;
            socklen_t len = sizeof(sin);
            if (getsockname(fd, (struct sockaddr *)&sin, &len) == 0) {
                actual = ntohs(sin.sin_port);
            }
        }
    }
    if (fd < 0) return NO;

    _listenFd = fd;
    _boundPort = actual;
    _running = YES;

    [EWFStats shared].serverRunning = YES;
    [EWFStats shared].port = actual;
    [[EWFLocalDns shared] startWithPort:actual];

    // Timer de 1s para velocidad en vivo
    dispatch_queue_t tq = dispatch_get_global_queue(QOS_CLASS_UTILITY, 0);
    _statsTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, tq);
    dispatch_source_set_timer(_statsTimer, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC, 100 * NSEC_PER_MSEC);
    dispatch_source_set_event_handler(_statsTimer, ^{
        [[EWFStats shared] tickSample];
    });
    dispatch_resume(_statsTimer);

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        while (self->_running) {
            struct sockaddr_in cli;
            socklen_t clen = sizeof(cli);
            int cfd = accept(self->_listenFd, (struct sockaddr *)&cli, &clen);
            if (cfd < 0) {
                if (!self->_running) break;
                continue;
            }
            int yes = 1;
            setsockopt(cfd, SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof(yes));
            dispatch_async(self->_connQueue, ^{
                @autoreleasepool {
                    [self handleClientFd:cfd];
                }
            });
        }
    });

    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:[EWFStats shared]];
    });
    return YES;
}

- (void)stop {
    if (!_running) return;
    _running = NO;
    if (_statsTimer) {
        dispatch_source_cancel(_statsTimer);
        _statsTimer = nil;
    }
    if (_listenFd >= 0) {
        shutdown(_listenFd, SHUT_RDWR);
        close(_listenFd);
        _listenFd = -1;
    }
    [[EWFLocalDns shared] stop];
    [EWFStats shared].serverRunning = NO;
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:[EWFStats shared]];
    });
}

#pragma mark - HTTP Helpers

static BOOL sendBytes(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t sent = 0;
    while (sent < len) {
        ssize_t w = send(fd, p + sent, len - sent, 0);
        if (w <= 0) return NO;
        sent += (size_t)w;
    }
    return YES;
}

- (void)sendResponse:(int)fd status:(int)code statusText:(NSString *)stText headers:(nullable NSDictionary<NSString *, NSString *> *)hdrs body:(nullable NSData *)body {
    NSMutableString *h = [NSMutableString stringWithFormat:@"HTTP/1.1 %d %@\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n", code, stText];
    for (NSString *k in hdrs) {
        [h appendFormat:@"%@: %@\r\n", k, hdrs[k]];
    }
    if (!hdrs[@"Content-Length"] && body) {
        [h appendFormat:@"Content-Length: %lu\r\n", (unsigned long)body.length];
    }
    [h appendString:@"\r\n"];
    NSData *hd = [h dataUsingEncoding:NSUTF8StringEncoding];
    sendBytes(fd, hd.bytes, hd.length);
    if (body.length) sendBytes(fd, body.bytes, body.length);
}

- (void)sendJson:(int)fd status:(int)code obj:(id)obj {
    NSData *d = [NSJSONSerialization dataWithJSONObject:obj options:0 error:nil] ?: [@"{}" dataUsingEncoding:NSUTF8StringEncoding];
    [self sendResponse:fd status:code statusText:(code == 200 ? @"OK" : @"Error") headers:@{@"Content-Type": @"application/json; charset=utf-8"} body:d];
}

- (NSDictionary<NSString *, NSString *> *)parseQuery:(NSString *)query {
    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    if (!query.length) return dict;
    for (NSString *pair in [query componentsSeparatedByString:@"&"]) {
        NSRange eq = [pair rangeOfString:@"="];
        if (eq.location == NSNotFound) continue;
        NSString *k = [[pair substringToIndex:eq.location] stringByReplacingOccurrencesOfString:@"+" withString:@" "].stringByRemovingPercentEncoding ?: @"";
        NSString *v = [[pair substringFromIndex:eq.location + 1] stringByReplacingOccurrencesOfString:@"+" withString:@" "].stringByRemovingPercentEncoding ?: @"";
        dict[k] = v;
    }
    return dict;
}

- (nullable NSString *)extractTokenFromHeaders:(NSDictionary<NSString *, NSString *> *)headers {
    NSString *cookie = headers[@"cookie"];
    if (cookie.length) {
        for (NSString *part in [cookie componentsSeparatedByString:@";"]) {
            NSString *tr = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if ([tr hasPrefix:@"ewf_token="]) {
                return [tr substringFromIndex:10];
            }
        }
    }
    return headers[@"x-ewf-token"];
}

- (NSData *)readRemainingBodyFromFd:(int)fd buffered:(NSData *)buf length:(uint64_t)contentLen {
    NSMutableData *out = [NSMutableData dataWithData:buf];
    uint8_t tmp[32768];
    while (out.length < contentLen) {
        size_t need = (size_t)MIN((uint64_t)sizeof(tmp), contentLen - out.length);
        ssize_t n = recv(fd, tmp, need, 0);
        if (n <= 0) break;
        [out appendBytes:tmp length:(NSUInteger)n];
    }
    if (out.length > contentLen) out.length = (NSUInteger)contentLen;
    return out;
}

- (BOOL)streamFd:(int)inFd toFile:(NSString *)destPath buffered:(NSData *)buf contentLength:(uint64_t)contentLen append:(BOOL)append transferName:(NSString *)tname {
    int flags = O_WRONLY | O_CREAT | (append ? O_APPEND : O_TRUNC);
    int outFd = open(destPath.fileSystemRepresentation, flags, 0644);
    if (outFd < 0) return NO;

    EWFTransferItem *tr = [[EWFStats shared] beginTransfer:tname direction:@"upload" totalBytes:contentLen];
    uint64_t written = 0;

    if (buf.length > 0) {
        size_t take = (size_t)MIN((uint64_t)buf.length, contentLen);
        if (take > 0) {
            write(outFd, buf.bytes, take);
            written += take;
            [[EWFStats shared] addRxBytes:take];
            [[EWFStats shared] updateTransfer:tr.transferId done:written];
        }
    }

    uint8_t tmp[65536];
    while (written < contentLen) {
        if ([[EWFStats shared] isTransferCancelled:tr.transferId]) break;
        size_t need = (size_t)MIN((uint64_t)sizeof(tmp), contentLen - written);
        ssize_t n = recv(inFd, tmp, need, 0);
        if (n <= 0) break;
        write(outFd, tmp, (size_t)n);
        written += (uint64_t)n;
        [[EWFStats shared] addRxBytes:(uint64_t)n];
        [[EWFStats shared] updateTransfer:tr.transferId done:written];
    }
    close(outFd);
    [[EWFStats shared] finishTransfer:tr.transferId];
    return (written == contentLen);
}

#pragma mark - Request Dispatcher

- (void)handleClientFd:(int)fd {
    @try {
        NSMutableData *raw = [NSMutableData data];
        uint8_t buf[8192];
        NSInteger headerEnd = -1;
        NSData *sep = [@"\r\n\r\n" dataUsingEncoding:NSUTF8StringEncoding];

        while (headerEnd < 0 && raw.length < 65536) {
            ssize_t n = recv(fd, buf, sizeof(buf), 0);
            if (n <= 0) break;
            [raw appendBytes:buf length:(NSUInteger)n];
            NSRange r = [raw rangeOfData:sep options:0 range:NSMakeRange(0, raw.length)];
            if (r.location != NSNotFound) {
                headerEnd = (NSInteger)(r.location + 4);
                break;
            }
        }
        if (headerEnd < 0) { close(fd); return; }

        NSString *headStr = [[NSString alloc] initWithData:[raw subdataWithRange:NSMakeRange(0, (NSUInteger)headerEnd)]
                                                  encoding:NSUTF8StringEncoding];
        NSArray<NSString *> *lines = [headStr componentsSeparatedByString:@"\r\n"];
        NSArray<NSString *> *reqParts = [lines.firstObject componentsSeparatedByString:@" "];
        if (reqParts.count < 2) { close(fd); return; }

        NSString *method = reqParts[0].uppercaseString;
        NSString *target = reqParts[1];
        NSString *path = target;
        NSString *queryStr = @"";
        NSRange qm = [target rangeOfString:@"?"];
        if (qm.location != NSNotFound) {
            path = [target substringToIndex:qm.location];
            queryStr = [target substringFromIndex:qm.location + 1];
        }
        NSDictionary<NSString *, NSString *> *query = [self parseQuery:queryStr];

        NSMutableDictionary<NSString *, NSString *> *headers = [NSMutableDictionary dictionary];
        for (NSUInteger i = 1; i < lines.count; i++) {
            NSString *ln = lines[i];
            NSRange col = [ln rangeOfString:@":"];
            if (col.location == NSNotFound) continue;
            NSString *k = [[ln substringToIndex:col.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].lowercaseString;
            NSString *v = [[ln substringFromIndex:col.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            headers[k] = v;
        }

        if ([[headers[@"expect"] lowercaseString] isEqualToString:@"100-continue"]) {
            const char *c100 = "HTTP/1.1 100 Continue\r\n\r\n";
            sendBytes(fd, c100, strlen(c100));
        }

        uint64_t contentLen = (uint64_t)strtoull((headers[@"content-length"] ?: @"0").UTF8String, NULL, 10);
        NSData *leftover = (raw.length > (NSUInteger)headerEnd)
            ? [raw subdataWithRange:NSMakeRange((NSUInteger)headerEnd, raw.length - (NSUInteger)headerEnd)]
            : [NSData data];

        // Preflight CORS
        if ([method isEqualToString:@"OPTIONS"]) {
            [self sendResponse:fd status:204 statusText:@"No Content" headers:@{
                @"Access-Control-Allow-Methods": @"GET,POST,PUT,DELETE,HEAD,OPTIONS",
                @"Access-Control-Allow-Headers": @"Content-Type,X-EWF-Token"
            } body:[NSData data]];
            close(fd); return;
        }

        // Rutas publicas (Web UI + Auth)
        if ([path isEqualToString:@"/"] || [path isEqualToString:@"/index.html"]) {
            NSData *html = [[EWFWebUi htmlDocument] dataUsingEncoding:NSUTF8StringEncoding];
            [self sendResponse:fd status:200 statusText:@"OK" headers:@{@"Content-Type": @"text/html; charset=utf-8"} body:html];
            close(fd); return;
        }
        if ([path isEqualToString:@"/api/theme"]) {
            [self sendJson:fd status:200 obj:[[EWFThemeEngine shared] webThemeDictionary]];
            close(fd); return;
        }
        if ([path isEqualToString:@"/api/auth"]) {
            NSString *tok = [self extractTokenFromHeaders:headers];
            [self sendJson:fd status:200 obj:@{
                @"required": @([[EWFStats shared] isAuthEnabled]),
                @"authenticated": @([[EWFStats shared] validateToken:tok])
            }];
            close(fd); return;
        }
        if ([path isEqualToString:@"/api/login"] && [method isEqualToString:@"POST"]) {
            NSData *body = [self readRemainingBodyFromFd:fd buffered:leftover length:MIN(contentLen, (uint64_t)65536)];
            NSDictionary *j = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
            NSString *pw = j[@"password"] ?: @"";
            if (![[EWFStats shared] isAuthEnabled] || [pw isEqualToString:[EWFStats shared].authPassword]) {
                NSString *tok = [[EWFStats shared] issueSessionToken];
                NSData *resp = [NSJSONSerialization dataWithJSONObject:@{@"ok": @YES} options:0 error:nil];
                [self sendResponse:fd status:200 statusText:@"OK" headers:@{
                    @"Content-Type": @"application/json",
                    @"Set-Cookie": [NSString stringWithFormat:@"ewf_token=%@; Path=/; HttpOnly; SameSite=Lax", tok]
                } body:resp];
            } else {
                [self sendJson:fd status:401 obj:@{@"error": @"Invalid password"}];
            }
            close(fd); return;
        }
        if ([path isEqualToString:@"/api/logout"] && [method isEqualToString:@"POST"]) {
            NSString *tok = [self extractTokenFromHeaders:headers];
            if (tok) [[EWFStats shared] revokeToken:tok];
            [self sendResponse:fd status:200 statusText:@"OK" headers:@{
                @"Content-Type": @"application/json",
                @"Set-Cookie": @"ewf_token=; Max-Age=0; Path=/"
            } body:[@"{\"ok\":true}" dataUsingEncoding:NSUTF8StringEncoding]];
            close(fd); return;
        }

        // Comprobacion de sesion para /api/*
        NSString *tok = [self extractTokenFromHeaders:headers];
        if (![[EWFStats shared] validateToken:tok]) {
            [self sendJson:fd status:401 obj:@{@"error": @"Unauthorized"}];
            close(fd); return;
        }

        // Streaming uploads primero (no cargar archivo completo en RAM)
        if ([path isEqualToString:@"/api/upload"] && ([method isEqualToString:@"POST"] || [method isEqualToString:@"PUT"])) {
            [self handleDirectUploadFd:fd query:query leftover:leftover contentLen:contentLen];
            close(fd); return;
        }
        if ([path isEqualToString:@"/api/upload_chunk"] && ([method isEqualToString:@"POST"] || [method isEqualToString:@"PUT"])) {
            [self handleChunkUploadFd:fd query:query leftover:leftover contentLen:contentLen];
            close(fd); return;
        }

        // Download / Thumbnail / Range
        if ([path isEqualToString:@"/api/download"] && ([method isEqualToString:@"GET"] || [method isEqualToString:@"HEAD"])) {
            [self handleDownloadFd:fd query:query headers:headers headOnly:[method isEqualToString:@"HEAD"]];
            close(fd); return;
        }

        // Stream ZIP
        if ([path isEqualToString:@"/api/zip"] && [method isEqualToString:@"GET"]) {
            NSString *pathsStr = query[@"paths"] ?: @"";
            NSMutableArray *paths = [NSMutableArray array];
            for (NSString *p in [pathsStr componentsSeparatedByString:@"|"]) {
                if (p.length) [paths addObject:p];
            }
            NSString *hdr = @"HTTP/1.1 200 OK\r\nContent-Type: application/zip\r\nContent-Disposition: attachment; filename=\"ExpressiveWebFiles.zip\"\r\nConnection: close\r\nAccess-Control-Allow-Origin: *\r\n\r\n";
            NSData *hd = [hdr dataUsingEncoding:NSUTF8StringEncoding];
            sendBytes(fd, hd.bytes, hd.length);
            EWFTransferItem *tr = [[EWFStats shared] beginTransfer:@"ExpressiveWebFiles.zip" direction:@"download" totalBytes:0];
            [EWFZipper streamZipForVirtualPaths:paths toFd:fd transferId:tr.transferId];
            [[EWFStats shared] finishTransfer:tr.transferId];
            close(fd); return;
        }

        // Endpoints JSON / texto en memoria
        NSData *body = (contentLen > 0 && contentLen <= 16 * 1024 * 1024)
            ? [self readRemainingBodyFromFd:fd buffered:leftover length:contentLen]
            : [NSData data];

        [self handleJsonOrActionFd:fd method:method path:path query:query body:body];
    } @catch (NSException *ex) {
        [self sendJson:fd status:500 obj:@{@"error": ex.reason ?: @"Internal error"}];
    }
    close(fd);
}

- (void)handleJsonOrActionFd:(int)fd method:(NSString *)method path:(NSString *)path query:(NSDictionary<NSString *, NSString *> *)query body:(NSData *)body {
    if ([path isEqualToString:@"/api/status"]) {
        EWFStats *s = [EWFStats shared];
        NSMutableArray *act = [NSMutableArray array];
        for (EWFTransferItem *it in [s activeTransfersSnapshot]) {
            [act addObject:@{@"id": it.transferId, @"name": it.name, @"direction": it.direction, @"bytesDone": @(it.bytesDone), @"totalBytes": @(it.totalBytes)}];
        }
        NSMutableArray *rec = [NSMutableArray array];
        for (EWFTransferItem *it in [s recentTransfersSnapshot]) {
            [rec addObject:@{@"id": it.transferId, @"name": it.name, @"direction": it.direction, @"bytesDone": @(it.bytesDone), @"totalBytes": @(it.totalBytes)}];
        }
        [self sendJson:fd status:200 obj:@{
            @"running": @(s.serverRunning),
            @"port": @(s.port),
            @"hostIP": s.hostIP ?: @"",
            @"mdnsHost": s.mdnsHost ?: @"",
            @"rxBytesPerSec": @(s.rxBytesPerSec),
            @"txBytesPerSec": @(s.txBytesPerSec),
            @"active": act,
            @"recent": rec
        }];
        return;
    }

    if ([path isEqualToString:@"/api/volumes"]) {
        [self sendJson:fd status:200 obj:@{@"volumes": [EWFFileOps volumesInfo]}];
        return;
    }

    if ([path isEqualToString:@"/api/list"]) {
        NSString *vp = query[@"path"] ?: @"";
        NSMutableArray *entries = [[EWFFileOps listEntriesAtVirtualPath:vp] mutableCopy];
        NSString *sort = query[@"sort"] ?: @"name";
        if ([sort isEqualToString:@"size"]) {
            [entries sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                if ([a[@"isDir"] boolValue] != [b[@"isDir"] boolValue]) return [a[@"isDir"] boolValue] ? NSOrderedAscending : NSOrderedDescending;
                return [b[@"size"] compare:a[@"size"]];
            }];
        } else if ([sort isEqualToString:@"date"]) {
            [entries sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                if ([a[@"isDir"] boolValue] != [b[@"isDir"] boolValue]) return [a[@"isDir"] boolValue] ? NSOrderedAscending : NSOrderedDescending;
                return [b[@"mtime"] compare:a[@"mtime"]];
            }];
        }
        [self sendJson:fd status:200 obj:@{
            @"path": vp,
            @"entries": entries
        }];
        return;
    }

    if ([path isEqualToString:@"/api/search"]) {
        NSString *q = query[@"q"] ?: @"";
        NSString *root = query[@"root"] ?: @"";
        [self sendJson:fd status:200 obj:@{
            @"entries": [EWFFileOps searchQuery:q root:root]
        }];
        return;
    }

    if ([path isEqualToString:@"/api/analyze"]) {
        NSString *root = query[@"root"] ?: @"";
        [self sendJson:fd status:200 obj:[EWFFileOps analyzeStorageAtRoot:root]];
        return;
    }

    if ([path isEqualToString:@"/api/info"]) {
        NSString *vp = query[@"path"] ?: @"";
        BOOL hashes = [query[@"hashes"] isEqualToString:@"1"];
        NSDictionary *info = [EWFFileOps infoForVirtualPath:vp includeHashes:hashes];
        if (!info) [self sendJson:fd status:404 obj:@{@"error": @"Not found"}];
        else [self sendJson:fd status:200 obj:info];
        return;
    }

    if ([path isEqualToString:@"/api/text"]) {
        NSString *vp = query[@"path"] ?: @"";
        if ([method isEqualToString:@"GET"]) {
            NSError *err = nil;
            NSString *txt = [EWFFileOps readTextAtVirtualPath:vp error:&err];
            if (!txt) [self sendJson:fd status:404 obj:@{@"error": err.localizedDescription ?: @"Read error"}];
            else [self sendResponse:fd status:200 statusText:@"OK" headers:@{@"Content-Type": @"text/plain; charset=utf-8"} body:[txt dataUsingEncoding:NSUTF8StringEncoding]];
        } else {
            NSString *txt = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding] ?: @"";
            NSError *err = nil;
            BOOL ok = [EWFFileOps writeText:txt toVirtualPath:vp error:&err];
            [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
        }
        return;
    }

    NSDictionary *json = body.length ? [NSJSONSerialization JSONObjectWithData:body options:0 error:nil] : @{};
    NSError *err = nil;

    if ([path isEqualToString:@"/api/cancel"]) {
        [[EWFStats shared] cancelTransfer:json[@"id"]];
        [self sendJson:fd status:200 obj:@{@"ok": @YES}];
    } else if ([path isEqualToString:@"/api/mkdir"]) {
        BOOL ok = [EWFFileOps makeDirectoryAtVirtualPath:json[@"path"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/touch"]) {
        BOOL ok = [EWFFileOps touchFileAtVirtualPath:json[@"path"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/rename"]) {
        BOOL ok = [EWFFileOps renameVirtualPath:json[@"path"] ?: @"" toName:json[@"name"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/copy"]) {
        BOOL ok = [EWFFileOps copyVirtualPaths:json[@"paths"] ?: @[] toDir:json[@"dest"] ?: @"" move:NO error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/move"]) {
        BOOL ok = [EWFFileOps copyVirtualPaths:json[@"paths"] ?: @[] toDir:json[@"dest"] ?: @"" move:YES error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/delete_batch"]) {
        BOOL ok = [EWFFileOps deleteVirtualPaths:json[@"paths"] ?: @[] error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok), @"error": err.localizedDescription ?: @""}];
    } else if ([path isEqualToString:@"/api/file"] && [method isEqualToString:@"DELETE"]) {
        NSString *vp = query[@"path"] ?: @"";
        BOOL ok = [EWFFileOps deleteVirtualPaths:@[vp] error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/zip_create"]) {
        BOOL ok = [EWFZipper createZipAtVirtualPath:json[@"dest"] ?: @"archivo.zip" fromVirtualPaths:json[@"paths"] ?: @[] error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/archive_list"]) {
        NSArray *entries = [EWFZipper listZipEntriesAtVirtualPath:query[@"path"] ?: @"" error:&err];
        if (!entries) [self sendJson:fd status:400 obj:@{@"error": @"Invalid archive"}];
        else [self sendJson:fd status:200 obj:@{@"entries": entries}];
    } else if ([path isEqualToString:@"/api/extract"]) {
        BOOL ok = [EWFZipper extractZipAtVirtualPath:json[@"path"] ?: @"" toVirtualDir:json[@"dest"] error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/photo_favorite"]) {
        BOOL fav = [json[@"favorite"] boolValue];
        BOOL ok = [[EWFPhotoBridge shared] setFavorite:fav forVirtualPath:json[@"path"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/photo_album_create"]) {
        BOOL ok = [[EWFPhotoBridge shared] createAlbumNamed:json[@"name"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/photo_album_add"]) {
        BOOL ok = [[EWFPhotoBridge shared] addVirtualPaths:json[@"paths"] ?: @[] toAlbumPath:json[@"album"] ?: @"" error:&err];
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else if ([path isEqualToString:@"/api/upload_init"]) {
        NSString *sid = [NSUUID UUID].UUIDString;
        NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"ewf_up_%@", sid]];
        [[NSData data] writeToFile:tmpPath atomically:YES];
        @synchronized (_uploadSessions) { _uploadSessions[sid] = tmpPath; }
        [self sendJson:fd status:200 obj:@{@"id": sid}];
    } else if ([path isEqualToString:@"/api/upload_finish"]) {
        NSString *sid = json[@"id"] ?: @"";
        NSString *destDir = json[@"path"] ?: @"";
        NSString *name = [(NSString *)(json[@"name"] ?: @"archivo.bin") lastPathComponent];
        NSString *tmpPath = nil;
        @synchronized (_uploadSessions) { tmpPath = _uploadSessions[sid]; [_uploadSessions removeObjectForKey:sid]; }
        if (!tmpPath) { [self sendJson:fd status:404 obj:@{@"error": @"Unknown upload id"}]; return; }
        BOOL ok = NO;
        if ([EWFPhotoBridge isPhotosPath:destDir]) {
            ok = [[EWFPhotoBridge shared] saveFileToPhotos:[NSURL fileURLWithPath:tmpPath] albumVirtualPath:destDir error:&err];
            [[NSFileManager defaultManager] removeItemAtPath:tmpPath error:nil];
        } else {
            NSString *destFullDir = [EWFFileOps resolveDocumentsPath:destDir];
            NSString *destFull = [destFullDir stringByAppendingPathComponent:name];
            [[NSFileManager defaultManager] removeItemAtPath:destFull error:nil];
            ok = [[NSFileManager defaultManager] moveItemAtPath:tmpPath toPath:destFull error:&err];
        }
        [self sendJson:fd status:(ok ? 200 : 400) obj:@{@"ok": @(ok)}];
    } else {
        [self sendJson:fd status:404 obj:@{@"error": @"Endpoint not found"}];
    }
}

- (void)handleDirectUploadFd:(int)fd query:(NSDictionary<NSString *, NSString *> *)query leftover:(NSData *)leftover contentLen:(uint64_t)contentLen {
    NSString *destDir = query[@"path"] ?: @"";
    NSString *name = (query[@"name"] ?: @"upload.bin").lastPathComponent;
    BOOL toPhotos = [EWFPhotoBridge isPhotosPath:destDir];

    NSString *targetPath = nil;
    if (toPhotos) {
        targetPath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"ewf_p_%@_%@", [NSUUID UUID].UUIDString, name]];
    } else {
        NSString *dir = [EWFFileOps resolveDocumentsPath:destDir];
        if (!dir) { [self sendJson:fd status:403 obj:@{@"error": @"Invalid path"}]; return; }
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        targetPath = [dir stringByAppendingPathComponent:name];
    }

    BOOL ok = [self streamFd:fd toFile:targetPath buffered:leftover contentLength:contentLen append:NO transferName:name];
    if (ok && toPhotos) {
        ok = [[EWFPhotoBridge shared] saveFileToPhotos:[NSURL fileURLWithPath:targetPath] albumVirtualPath:destDir error:nil];
        [[NSFileManager defaultManager] removeItemAtPath:targetPath error:nil];
    }
    [self sendJson:fd status:(ok ? 200 : 500) obj:@{@"ok": @(ok)}];
}

- (void)handleChunkUploadFd:(int)fd query:(NSDictionary<NSString *, NSString *> *)query leftover:(NSData *)leftover contentLen:(uint64_t)contentLen {
    NSString *sid = query[@"id"] ?: @"";
    NSString *tmpPath = nil;
    @synchronized (_uploadSessions) { tmpPath = _uploadSessions[sid]; }
    if (!tmpPath) { [self sendJson:fd status:404 obj:@{@"error": @"Invalid session"}]; return; }
    BOOL ok = [self streamFd:fd toFile:tmpPath buffered:leftover contentLength:contentLen append:YES transferName:@"chunk"];
    [self sendJson:fd status:(ok ? 200 : 500) obj:@{@"ok": @(ok)}];
}

- (void)handleDownloadFd:(int)fd query:(NSDictionary<NSString *, NSString *> *)query headers:(NSDictionary<NSString *, NSString *> *)headers headOnly:(BOOL)headOnly {
    NSString *vp = query[@"path"] ?: @"";
    BOOL isThumb = [query[@"thumb"] isEqualToString:@"1"];
    BOOL isInline = [query[@"inline"] isEqualToString:@"1"];

    if ([EWFPhotoBridge isPhotosPath:vp]) {
        if (isThumb) {
            NSData *thumb = [[EWFPhotoBridge shared] thumbnailDataForVirtualPath:vp size:240.0];
            if (!thumb) { [self sendJson:fd status:404 obj:@{@"error": @"No thumbnail"}]; return; }
            [self sendResponse:fd status:200 statusText:@"OK" headers:@{
                @"Content-Type": @"image/jpeg",
                @"Cache-Control": @"max-age=3600"
            } body:(headOnly ? [NSData data] : thumb)];
            return;
        }
        NSError *err = nil;
        NSURL *tmp = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:vp error:&err];
        if (!tmp) { [self sendJson:fd status:404 obj:@{@"error": err.localizedDescription ?: @"Not found"}]; return; }
        [self streamFileAtPath:tmp.path displayName:vp.lastPathComponent toFd:fd headers:headers isInline:isInline headOnly:headOnly];
        [[NSFileManager defaultManager] removeItemAtURL:tmp error:nil];
        return;
    }

    NSString *full = [EWFFileOps resolveDocumentsPath:vp];
    BOOL isDir = NO;
    if (!full || ![[NSFileManager defaultManager] fileExistsAtPath:full isDirectory:&isDir] || isDir) {
        [self sendJson:fd status:404 obj:@{@"error": @"Not found"}];
        return;
    }
    if (isThumb) {
        UIImage *img = [UIImage imageWithContentsOfFile:full];
        if (img) {
            CGFloat maxSide = 240.0;
            CGFloat scale = MIN(maxSide / MAX(1, img.size.width), maxSide / MAX(1, img.size.height));
            CGSize sz = CGSizeMake(MAX(1, floor(img.size.width * scale)), MAX(1, floor(img.size.height * scale)));
            UIGraphicsBeginImageContextWithOptions(sz, YES, 1.0);
            [img drawInRect:CGRectMake(0, 0, sz.width, sz.height)];
            UIImage *sm = UIGraphicsGetImageFromCurrentImageContext();
            UIGraphicsEndImageContext();
            NSData *jpg = UIImageJPEGRepresentation(sm ?: img, 0.75);
            if (jpg) {
                [self sendResponse:fd status:200 statusText:@"OK" headers:@{@"Content-Type": @"image/jpeg"} body:jpg];
                return;
            }
        }
    }
    [self streamFileAtPath:full displayName:full.lastPathComponent toFd:fd headers:headers isInline:isInline headOnly:headOnly];
}

- (void)streamFileAtPath:(NSString *)filePath displayName:(NSString *)name toFd:(int)fd headers:(NSDictionary<NSString *, NSString *> *)headers isInline:(BOOL)isInline headOnly:(BOOL)headOnly {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:filePath error:nil];
    uint64_t total = [attrs fileSize];
    uint64_t start = 0;
    uint64_t end = total > 0 ? total - 1 : 0;
    BOOL partial = NO;

    NSString *rangeHdr = headers[@"range"];
    if ([rangeHdr hasPrefix:@"bytes="]) {
        NSString *spec = [rangeHdr substringFromIndex:6];
        NSArray<NSString *> *parts = [spec componentsSeparatedByString:@"-"];
        if (parts.count >= 1 && parts[0].length) start = (uint64_t)[parts[0] longLongValue];
        if (parts.count >= 2 && parts[1].length) end = MIN(end, (uint64_t)[parts[1] longLongValue]);
        if (start <= end && total > 0) partial = YES;
    }

    uint64_t length = (total == 0) ? 0 : (end - start + 1);
    NSString *mime = [EWFFileOps mimeTypeForExtension:name.pathExtension];
    NSString *disp = isInline ? @"inline" : [NSString stringWithFormat:@"attachment; filename=\"%@\"", [name stringByReplacingOccurrencesOfString:@"\"" withString:@"_"]];

    NSMutableString *hdr = [NSMutableString stringWithFormat:
        @"HTTP/1.1 %@ %@\r\n"
        @"Content-Type: %@\r\n"
        @"Content-Disposition: %@\r\n"
        @"Accept-Ranges: bytes\r\n"
        @"Content-Length: %llu\r\n"
        @"Connection: close\r\n"
        @"Access-Control-Allow-Origin: *\r\n",
        partial ? @"206" : @"200",
        partial ? @"Partial Content" : @"OK",
        mime, disp, length];
    if (partial) {
        [hdr appendFormat:@"Content-Range: bytes %llu-%llu/%llu\r\n", start, end, total];
    }
    [hdr appendString:@"\r\n"];

    NSData *hd = [hdr dataUsingEncoding:NSUTF8StringEncoding];
    sendBytes(fd, hd.bytes, hd.length);
    if (headOnly || length == 0) return;

    int inFd = open(filePath.fileSystemRepresentation, O_RDONLY);
    if (inFd < 0) return;
    if (start > 0) lseek(inFd, (off_t)start, SEEK_SET);

    EWFTransferItem *tr = [[EWFStats shared] beginTransfer:name direction:@"download" totalBytes:length];
    uint8_t buf[65536];
    uint64_t sent = 0;
    while (sent < length) {
        if ([[EWFStats shared] isTransferCancelled:tr.transferId]) break;
        size_t chunk = (size_t)MIN((uint64_t)sizeof(buf), length - sent);
        ssize_t r = read(inFd, buf, chunk);
        if (r <= 0) break;
        if (!sendBytes(fd, buf, (size_t)r)) break;
        sent += (uint64_t)r;
        [[EWFStats shared] addTxBytes:(uint64_t)r];
        [[EWFStats shared] updateTransfer:tr.transferId done:sent];
    }
    close(inFd);
    [[EWFStats shared] finishTransfer:tr.transferId];
}

@end
