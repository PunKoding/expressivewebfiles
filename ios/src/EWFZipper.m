#import "EWFZipper.h"
#import "EWFFileOps.h"
#import "EWFPhotoBridge.h"
#import "EWFStats.h"
#import <zlib.h>
#include <unistd.h>

static BOOL writeAllFd(int fd, const void *buf, size_t len) {
    const uint8_t *p = (const uint8_t *)buf;
    size_t sent = 0;
    while (sent < len) {
        ssize_t w = write(fd, p + sent, len - sent);
        if (w <= 0) return NO;
        sent += (size_t)w;
    }
    return YES;
}

static void writeLE16(NSMutableData *d, uint16_t v) {
    uint8_t b[2] = { (uint8_t)(v & 0xFF), (uint8_t)((v >> 8) & 0xFF) };
    [d appendBytes:b length:2];
}

static void writeLE32(NSMutableData *d, uint32_t v) {
    uint8_t b[4] = {
        (uint8_t)(v & 0xFF), (uint8_t)((v >> 8) & 0xFF),
        (uint8_t)((v >> 16) & 0xFF), (uint8_t)((v >> 24) & 0xFF)
    };
    [d appendBytes:b length:4];
}

static uint16_t readLE16(const uint8_t *p) {
    return (uint16_t)p[0] | ((uint16_t)p[1] << 8);
}

static uint32_t readLE32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}

@interface EWFZipCDEntry : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, assign) uint16_t method;
@property (nonatomic, assign) uint32_t crc;
@property (nonatomic, assign) uint32_t compSize;
@property (nonatomic, assign) uint32_t uncompSize;
@property (nonatomic, assign) uint32_t offset;
@end
@implementation EWFZipCDEntry
@end

@implementation EWFZipper

+ (void)collectEntriesForVirtualPath:(NSString *)vpath
                          archiveBase:(NSString *)baseName
                             intoList:(NSMutableArray<NSDictionary *> *)list
                            tempFiles:(NSMutableArray<NSURL *> *)tempFiles {
    if ([EWFPhotoBridge isPhotosPath:vpath]) {
        // Si es un album (@photos/Recientes), expandir sus elementos
        NSArray<NSString *> *parts = [vpath componentsSeparatedByString:@"/"];
        if (parts.count == 2) {
            NSArray *items = [[EWFPhotoBridge shared] listEntriesAtVirtualPath:vpath];
            for (NSDictionary *it in items) {
                if (![it[@"isDir"] boolValue]) {
                    NSString *entryName = [baseName stringByAppendingPathComponent:it[@"name"]];
                    [list addObject:@{@"vpath": it[@"path"], @"entry": entryName, @"isPhotos": @YES}];
                }
            }
        } else if (parts.count >= 3) {
            [list addObject:@{@"vpath": vpath, @"entry": baseName, @"isPhotos": @YES}];
        }
        return;
    }

    NSString *full = [EWFFileOps resolveDocumentsPath:vpath];
    if (!full) return;
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:full isDirectory:&isDir]) return;
    if (!isDir) {
        [list addObject:@{@"file": full, @"entry": baseName, @"isPhotos": @NO}];
        return;
    }

    NSDirectoryEnumerator *en = [fm enumeratorAtPath:full];
    for (NSString *rel in en) {
        if ([rel.lastPathComponent isEqualToString:@".DS_Store"]) continue;
        NSString *subFull = [full stringByAppendingPathComponent:rel];
        BOOL subDir = NO;
        [fm fileExistsAtPath:subFull isDirectory:&subDir];
        if (!subDir) {
            [list addObject:@{@"file": subFull, @"entry": [baseName stringByAppendingPathComponent:rel], @"isPhotos": @NO}];
        }
    }
}

+ (BOOL)writeZipToFd:(int)fd virtualPaths:(NSArray<NSString *> *)virtualPaths transferId:(nullable NSString *)transferId {
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
    NSMutableArray<NSURL *> *tempFiles = [NSMutableArray array];

    for (NSString *vp in virtualPaths) {
        NSString *base = vp.lastPathComponent.length ? vp.lastPathComponent : @"archivo";
        [self collectEntriesForVirtualPath:vp archiveBase:base intoList:entries tempFiles:tempFiles];
    }

    uint64_t cursor = 0;
    NSMutableArray<EWFZipCDEntry *> *cd = [NSMutableArray arrayWithCapacity:entries.count];

    for (NSDictionary *item in entries) {
        if (transferId && [[EWFStats shared] isTransferCancelled:transferId]) {
            for (NSURL *u in tempFiles) [[NSFileManager defaultManager] removeItemAtURL:u error:nil];
            return NO;
        }

        NSString *filePath = item[@"file"];
        NSURL *tmpExported = nil;
        if ([item[@"isPhotos"] boolValue]) {
            tmpExported = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:item[@"vpath"] error:nil];
            if (!tmpExported) continue;
            filePath = tmpExported.path;
            [tempFiles addObject:tmpExported];
        }

        NSData *raw = [NSData dataWithContentsOfFile:filePath options:NSDataReadingMappedIfSafe error:nil];
        if (!raw) continue;

        uint32_t uncomp = (uint32_t)raw.length;
        uint32_t crc = (uint32_t)crc32(0L, (const Bytef *)raw.bytes, (uInt)raw.length);

        // Para fotos/videos ya comprimidos usamos Store (0) para ir al maximo de velocidad en el iPhone 7
        NSString *ext = [item[@"entry"] pathExtension].lowercaseString;
        BOOL precompressed = [@[@"jpg", @"jpeg", @"png", @"heic", @"heif", @"webp", @"mov", @"mp4", @"m4v", @"zip", @"mp3", @"m4a", @"pdf"] containsObject:ext];

        uint16_t method = 0;
        NSData *payload = raw;
        if (!precompressed && raw.length > 64) {
            z_stream zs;
            memset(&zs, 0, sizeof(zs));
            if (deflateInit2(&zs, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -MAX_WBITS, 8, Z_DEFAULT_STRATEGY) == Z_OK) {
                NSMutableData *comp = [NSMutableData dataWithLength:raw.length + 128];
                zs.next_in = (Bytef *)raw.bytes;
                zs.avail_in = (uInt)raw.length;
                zs.next_out = (Bytef *)comp.mutableBytes;
                zs.avail_out = (uInt)comp.length;
                if (deflate(&zs, Z_FINISH) == Z_STREAM_END && zs.total_out < raw.length) {
                    comp.length = zs.total_out;
                    payload = comp;
                    method = 8;
                }
                deflateEnd(&zs);
            }
        }

        NSData *nameData = [item[@"entry"] dataUsingEncoding:NSUTF8StringEncoding];
        NSMutableData *lh = [NSMutableData dataWithCapacity:30 + nameData.length];
        writeLE32(lh, 0x04034B50);
        writeLE16(lh, 20);      // version needed
        writeLE16(lh, 0x0800);  // UTF-8 flag
        writeLE16(lh, method);
        writeLE16(lh, 0);
        writeLE16(lh, 0);
        writeLE32(lh, crc);
        writeLE32(lh, (uint32_t)payload.length);
        writeLE32(lh, uncomp);
        writeLE16(lh, (uint16_t)nameData.length);
        writeLE16(lh, 0);
        [lh appendData:nameData];

        if (!writeAllFd(fd, lh.bytes, lh.length) || !writeAllFd(fd, payload.bytes, payload.length)) {
            for (NSURL *u in tempFiles) [[NSFileManager defaultManager] removeItemAtURL:u error:nil];
            return NO;
        }

        EWFZipCDEntry *ce = [EWFZipCDEntry new];
        ce.name = item[@"entry"];
        ce.method = method;
        ce.crc = crc;
        ce.compSize = (uint32_t)payload.length;
        ce.uncompSize = uncomp;
        ce.offset = (uint32_t)cursor;
        [cd addObject:ce];

        uint64_t written = lh.length + payload.length;
        cursor += written;
        [[EWFStats shared] addTxBytes:written];
        if (transferId) [[EWFStats shared] updateTransfer:transferId done:cursor];

        if (tmpExported) {
            [[NSFileManager defaultManager] removeItemAtURL:tmpExported error:nil];
        }
    }

    uint32_t cdStart = (uint32_t)cursor;
    NSMutableData *cdBuf = [NSMutableData data];
    for (EWFZipCDEntry *ce in cd) {
        NSData *nameData = [ce.name dataUsingEncoding:NSUTF8StringEncoding];
        writeLE32(cdBuf, 0x02014B50);
        writeLE16(cdBuf, 20);
        writeLE16(cdBuf, 20);
        writeLE16(cdBuf, 0x0800);
        writeLE16(cdBuf, ce.method);
        writeLE16(cdBuf, 0);
        writeLE16(cdBuf, 0);
        writeLE32(cdBuf, ce.crc);
        writeLE32(cdBuf, ce.compSize);
        writeLE32(cdBuf, ce.uncompSize);
        writeLE16(cdBuf, (uint16_t)nameData.length);
        writeLE16(cdBuf, 0);
        writeLE16(cdBuf, 0);
        writeLE16(cdBuf, 0);
        writeLE16(cdBuf, 0);
        writeLE32(cdBuf, 0);
        writeLE32(cdBuf, ce.offset);
        [cdBuf appendData:nameData];
    }

    // End of central directory
    NSMutableData *eocd = [NSMutableData dataWithCapacity:22];
    writeLE32(eocd, 0x06054B50);
    writeLE16(eocd, 0);
    writeLE16(eocd, 0);
    writeLE16(eocd, (uint16_t)cd.count);
    writeLE16(eocd, (uint16_t)cd.count);
    writeLE32(eocd, (uint32_t)cdBuf.length);
    writeLE32(eocd, cdStart);
    writeLE16(eocd, 0);

    BOOL ok = writeAllFd(fd, cdBuf.bytes, cdBuf.length) && writeAllFd(fd, eocd.bytes, eocd.length);
    [[EWFStats shared] addTxBytes:cdBuf.length + eocd.length];
    for (NSURL *u in tempFiles) [[NSFileManager defaultManager] removeItemAtURL:u error:nil];
    return ok;
}

+ (BOOL)streamZipForVirtualPaths:(NSArray<NSString *> *)virtualPaths toFd:(int)fd transferId:(nullable NSString *)transferId {
    return [self writeZipToFd:fd virtualPaths:virtualPaths transferId:transferId];
}

+ (BOOL)createZipAtVirtualPath:(NSString *)destZipVirtualPath
                fromVirtualPaths:(NSArray<NSString *> *)sources
                           error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [EWFFileOps resolveDocumentsPath:destZipVirtualPath];
    if (!full) return NO;
    [[NSFileManager defaultManager] createDirectoryAtPath:[full stringByDeletingLastPathComponent]
                              withIntermediateDirectories:YES attributes:nil error:nil];
    int fd = open(full.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) {
        if (error) *error = [NSError errorWithDomain:NSPOSIXErrorDomain code:errno userInfo:nil];
        return NO;
    }
    BOOL ok = [self writeZipToFd:fd virtualPaths:sources transferId:nil];
    close(fd);
    return ok;
}

+ (nullable NSArray<NSDictionary<NSString *, id> *> *)listZipEntriesAtVirtualPath:(NSString *)zipVirtualPath
                                                                            error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [EWFFileOps resolveDocumentsPath:zipVirtualPath];
    if (!full) return nil;
    NSData *data = [NSData dataWithContentsOfFile:full options:NSDataReadingMappedIfSafe error:error];
    if (!data || data.length < 22) return nil;

    const uint8_t *b = (const uint8_t *)data.bytes;
    NSInteger eocdOff = -1;
    NSInteger minOff = MAX(0, (NSInteger)data.length - 65558);
    for (NSInteger i = (NSInteger)data.length - 22; i >= minOff; i--) {
        if (readLE32(b + i) == 0x06054B50) { eocdOff = i; break; }
    }
    if (eocdOff < 0) return nil;

    uint16_t count = readLE16(b + eocdOff + 10);
    uint32_t cdOff = readLE32(b + eocdOff + 16);
    if (cdOff >= data.length) return nil;

    NSMutableArray *list = [NSMutableArray array];
    NSUInteger pos = cdOff;
    for (uint16_t i = 0; i < count && pos + 46 <= data.length; i++) {
        if (readLE32(b + pos) != 0x02014B50) break;
        uint32_t compSize = readLE32(b + pos + 20);
        uint32_t uncompSize = readLE32(b + pos + 24);
        uint16_t nameLen = readLE16(b + pos + 28);
        uint16_t extraLen = readLE16(b + pos + 30);
        uint16_t commentLen = readLE16(b + pos + 32);
        if (pos + 46 + nameLen > data.length) break;
        NSString *name = [[NSString alloc] initWithBytes:(b + pos + 46) length:nameLen encoding:NSUTF8StringEncoding] ?: @"";
        [list addObject:@{
            @"name": name,
            @"size": @(uncompSize),
            @"compressedSize": @(compSize),
            @"isDir": @([name hasSuffix:@"/"])
        }];
        pos += 46 + nameLen + extraLen + commentLen;
    }
    return list;
}

+ (BOOL)extractZipAtVirtualPath:(NSString *)zipVirtualPath
                     toVirtualDir:(nullable NSString *)destVirtualDir
                            error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [EWFFileOps resolveDocumentsPath:zipVirtualPath];
    NSString *destRoot = [EWFFileOps resolveDocumentsPath:destVirtualDir ?: [zipVirtualPath stringByDeletingLastPathComponent]];
    if (!full || !destRoot) return NO;

    NSData *data = [NSData dataWithContentsOfFile:full options:NSDataReadingMappedIfSafe error:error];
    if (!data || data.length < 22) return NO;

    const uint8_t *b = (const uint8_t *)data.bytes;
    NSInteger eocdOff = -1;
    NSInteger minOff = MAX(0, (NSInteger)data.length - 65558);
    for (NSInteger i = (NSInteger)data.length - 22; i >= minOff; i--) {
        if (readLE32(b + i) == 0x06054B50) { eocdOff = i; break; }
    }
    if (eocdOff < 0) return NO;

    uint16_t count = readLE16(b + eocdOff + 10);
    uint32_t cdOff = readLE32(b + eocdOff + 16);
    NSUInteger pos = cdOff;
    NSFileManager *fm = [NSFileManager defaultManager];

    for (uint16_t i = 0; i < count && pos + 46 <= data.length; i++) {
        if (readLE32(b + pos) != 0x02014B50) break;
        uint16_t method = readLE16(b + pos + 10);
        uint32_t compSize = readLE32(b + pos + 20);
        uint32_t uncompSize = readLE32(b + pos + 24);
        uint16_t nameLen = readLE16(b + pos + 28);
        uint16_t extraLen = readLE16(b + pos + 30);
        uint16_t commentLen = readLE16(b + pos + 32);
        uint32_t lhOff = readLE32(b + pos + 42);

        NSString *name = [[NSString alloc] initWithBytes:(b + pos + 46) length:nameLen encoding:NSUTF8StringEncoding] ?: @"";
        pos += 46 + nameLen + extraLen + commentLen;

        // Zip-Slip proteccion
        NSString *target = [[NSURL fileURLWithPath:[destRoot stringByAppendingPathComponent:name]] URLByStandardizingPath].path;
        if (![target hasPrefix:[destRoot stringByAppendingString:@"/"]] && ![target isEqualToString:destRoot]) continue;

        if ([name hasSuffix:@"/"]) {
            [fm createDirectoryAtPath:target withIntermediateDirectories:YES attributes:nil error:nil];
            continue;
        }
        if (lhOff + 30 > data.length || readLE32(b + lhOff) != 0x04034B50) continue;
        uint16_t lNameLen = readLE16(b + lhOff + 26);
        uint16_t lExtraLen = readLE16(b + lhOff + 28);
        NSUInteger dataStart = lhOff + 30 + lNameLen + lExtraLen;
        if (dataStart + compSize > data.length) continue;

        [fm createDirectoryAtPath:[target stringByDeletingLastPathComponent] withIntermediateDirectories:YES attributes:nil error:nil];

        if (method == 0) {
            NSData *slice = [NSData dataWithBytes:(b + dataStart) length:compSize];
            [slice writeToFile:target atomically:YES];
        } else if (method == 8) {
            z_stream zs;
            memset(&zs, 0, sizeof(zs));
            if (inflateInit2(&zs, -MAX_WBITS) == Z_OK) {
                NSMutableData *out = [NSMutableData dataWithLength:uncompSize];
                zs.next_in = (Bytef *)(b + dataStart);
                zs.avail_in = compSize;
                zs.next_out = (Bytef *)out.mutableBytes;
                zs.avail_out = uncompSize;
                if (inflate(&zs, Z_FINISH) == Z_STREAM_END) {
                    out.length = zs.total_out;
                    [out writeToFile:target atomically:YES];
                }
                inflateEnd(&zs);
            }
        }
    }
    return YES;
}

@end
