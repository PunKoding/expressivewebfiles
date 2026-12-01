#import "EWFFileOps.h"
#import "EWFPhotoBridge.h"
#import "EWFI18n.h"
#import <CommonCrypto/CommonDigest.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation EWFFileOps

+ (NSString *)documentsRoot {
    static NSString *root = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        root = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    });
    return root;
}

+ (void)ensureDocumentsReady {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *root = [self documentsRoot];
    [fm createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:nil];

    // iOS solo muestra la carpeta de la app en "Archivos -> En mi iPhone" cuando hay al menos un archivo en Documents
    NSArray *contents = [fm contentsOfDirectoryAtPath:root error:nil];
    if (contents.count == 0) {
        NSString *welcomePath = [root stringByAppendingPathComponent:@"Bienvenida.txt"];
        NSString *text = @"Expressive Web Files para iOS\n"
                         @"Esta carpeta 'Documentos' es visible directamente en la app Archivos (En mi iPhone -> Expressive Web Files)\n"
                         @"y también desde el portal web LAN (http://iphone.files.local:8080).\n";
        [text writeToFile:welcomePath atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
}

+ (nullable NSString *)resolveDocumentsPath:(nullable NSString *)virtualPath {
    NSString *root = [[NSURL fileURLWithPath:[self documentsRoot]] URLByResolvingSymlinksInPath].path;
    NSString *clean = virtualPath ?: @"";
    while ([clean hasPrefix:@"/"]) clean = [clean substringFromIndex:1];
    if (clean.length == 0 || [clean isEqualToString:@"Documents"]) return root;
    if ([EWFPhotoBridge isPhotosPath:clean]) return nil;

    NSString *candidate = [[NSURL fileURLWithPath:[root stringByAppendingPathComponent:clean]] URLByStandardizingPath].path;
    if (![candidate isEqualToString:root] && ![candidate hasPrefix:[root stringByAppendingString:@"/"]]) {
        return nil; // Prevenir path traversal
    }
    return candidate;
}

+ (NSString *)virtualPathFromDocumentsFile:(NSString *)absPath {
    NSString *root = [self documentsRoot];
    if ([absPath isEqualToString:root]) return @"";
    NSString *prefix = [root stringByAppendingString:@"/"];
    if ([absPath hasPrefix:prefix]) {
        return [absPath substringFromIndex:prefix.length];
    }
    return absPath.lastPathComponent ?: @"";
}

+ (NSString *)mimeTypeForExtension:(NSString *)ext {
    NSString *low = ext.lowercaseString;
    if (!low.length) return @"application/octet-stream";
    if ([low isEqualToString:@"heic"] || [low isEqualToString:@"heif"]) return @"image/heic";
    if ([low isEqualToString:@"jpg"] || [low isEqualToString:@"jpeg"]) return @"image/jpeg";
    if ([low isEqualToString:@"png"]) return @"image/png";
    if ([low isEqualToString:@"webp"]) return @"image/webp";
    if ([low isEqualToString:@"gif"]) return @"image/gif";
    if ([low isEqualToString:@"svg"]) return @"image/svg+xml";
    if ([low isEqualToString:@"mp4"] || [low isEqualToString:@"m4v"]) return @"video/mp4";
    if ([low isEqualToString:@"mov"]) return @"video/quicktime";
    if ([low isEqualToString:@"mp3"]) return @"audio/mpeg";
    if ([low isEqualToString:@"m4a"] || [low isEqualToString:@"aac"]) return @"audio/mp4";
    if ([low isEqualToString:@"wav"]) return @"audio/wav";
    if ([low isEqualToString:@"pdf"]) return @"application/pdf";
    if ([low isEqualToString:@"zip"]) return @"application/zip";
    if ([low isEqualToString:@"json"]) return @"application/json; charset=utf-8";
    if ([@[@"txt", @"md", @"log", @"csv", @"xml", @"html", @"htm", @"css", @"js", @"yml", @"yaml"] containsObject:low]) {
        return @"text/plain; charset=utf-8";
    }
    UTType *ut = [UTType typeWithFilenameExtension:low];
    return ut.preferredMIMEType ?: @"application/octet-stream";
}

+ (NSArray<NSDictionary<NSString *, id> *> *)volumesInfo {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *fsAttr = [fm attributesOfFileSystemForPath:[self documentsRoot] error:nil];
    uint64_t totalSpace = [fsAttr[NSFileSystemSize] unsignedLongLongValue];
    uint64_t freeSpace = [fsAttr[NSFileSystemFreeSize] unsignedLongLongValue];

    return @[
        @{
            @"id": @"documents",
            @"name": [EWFI18n tr:@"vol_documents"],
            @"path": @"",
            @"totalBytes": @(totalSpace),
            @"freeBytes": @(freeSpace),
            @"isPhotos": @NO
        },
        @{
            @"id": @"photos",
            @"name": [EWFI18n tr:@"vol_photos"],
            @"path": EWFPhotosRootPrefix,
            @"totalBytes": @(totalSpace),
            @"freeBytes": @(freeSpace),
            @"isPhotos": @YES,
            @"authorized": @([[EWFPhotoBridge shared] isAuthorized])
        }
    ];
}

+ (NSArray<NSDictionary<NSString *, id> *> *)listEntriesAtVirtualPath:(nullable NSString *)virtualPath {
    if ([EWFPhotoBridge isPhotosPath:virtualPath]) {
        return [[EWFPhotoBridge shared] listEntriesAtVirtualPath:virtualPath ?: EWFPhotosRootPrefix];
    }

    NSString *dir = [self resolveDocumentsPath:virtualPath];
    if (!dir) return @[];

    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:dir error:nil];
    NSMutableArray<NSDictionary<NSString *, id> *> *items = [NSMutableArray arrayWithCapacity:names.count];

    for (NSString *name in names) {
        if ([name isEqualToString:@".DS_Store"]) continue;
        NSString *full = [dir stringByAppendingPathComponent:name];
        BOOL isDir = NO;
        [fm fileExistsAtPath:full isDirectory:&isDir];
        NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
        uint64_t size = isDir ? 0 : [attrs fileSize];
        NSDate *mod = attrs[NSFileModificationDate];
        int64_t mtime = mod ? (int64_t)([mod timeIntervalSince1970] * 1000.0) : 0;
        NSString *vp = [self virtualPathFromDocumentsFile:full];

        [items addObject:@{
            @"name": name,
            @"path": vp,
            @"isDir": @(isDir),
            @"size": @(size),
            @"mtime": @(mtime),
            @"ext": isDir ? @"" : (name.pathExtension.lowercaseString ?: @""),
            @"isPhotos": @NO
        }];
    }

    [items sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        BOOL ad = [a[@"isDir"] boolValue];
        BOOL bd = [b[@"isDir"] boolValue];
        if (ad != bd) return ad ? NSOrderedAscending : NSOrderedDescending;
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
    }];
    return items;
}

+ (NSDictionary<NSString *, NSString *> *)hashesForFile:(NSString *)filePath {
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:filePath];
    if (!fh) return @{};

    CC_MD5_CTX md5;
    CC_SHA256_CTX sha;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CC_MD5_Init(&md5);
#pragma clang diagnostic pop
    CC_SHA256_Init(&sha);

    while (true) {
        @autoreleasepool {
            NSData *chunk = [fh readDataOfLength:65536];
            if (chunk.length == 0) break;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            CC_MD5_Update(&md5, chunk.bytes, (CC_LONG)chunk.length);
#pragma clang diagnostic pop
            CC_SHA256_Update(&sha, chunk.bytes, (CC_LONG)chunk.length);
        }
    }
    [fh closeFile];

    unsigned char md5Buf[CC_MD5_DIGEST_LENGTH];
    unsigned char shaBuf[CC_SHA256_DIGEST_LENGTH];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CC_MD5_Final(md5Buf, &md5);
#pragma clang diagnostic pop
    CC_SHA256_Final(shaBuf, &sha);

    NSMutableString *md5Str = [NSMutableString stringWithCapacity:CC_MD5_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_MD5_DIGEST_LENGTH; i++) [md5Str appendFormat:@"%02x", md5Buf[i]];
    NSMutableString *shaStr = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [shaStr appendFormat:@"%02x", shaBuf[i]];
    return @{@"md5": md5Str, @"sha256": shaStr};
}

+ (nullable NSDictionary<NSString *, id> *)infoForVirtualPath:(NSString *)virtualPath includeHashes:(BOOL)hashes {
    if ([EWFPhotoBridge isPhotosPath:virtualPath]) {
        NSDictionary *info = [[EWFPhotoBridge shared] infoForVirtualPath:virtualPath];
        if (!info || !hashes) return info;
        NSURL *tmp = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:virtualPath error:nil];
        if (!tmp) return info;
        NSMutableDictionary *mut = [info mutableCopy];
        [mut addEntriesFromDictionary:[self hashesForFile:tmp.path]];
        [[NSFileManager defaultManager] removeItemAtURL:tmp error:nil];
        return mut;
    }

    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full) return nil;
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:full isDirectory:&isDir]) return nil;
    NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
    NSDate *mod = attrs[NSFileModificationDate];
    NSMutableDictionary *info = [@{
        @"name": full.lastPathComponent ?: @"Documentos",
        @"path": [self virtualPathFromDocumentsFile:full],
        @"isDir": @(isDir),
        @"size": @(isDir ? 0 : [attrs fileSize]),
        @"mtime": @(mod ? (int64_t)([mod timeIntervalSince1970] * 1000.0) : 0),
        @"ext": isDir ? @"" : (full.pathExtension.lowercaseString ?: @""),
        @"isPhotos": @NO
    } mutableCopy];

    if (hashes && !isDir) {
        [info addEntriesFromDictionary:[self hashesForFile:full]];
    }
    return info;
}

+ (BOOL)makeDirectoryAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full) return NO;
    return [[NSFileManager defaultManager] createDirectoryAtPath:full withIntermediateDirectories:YES attributes:nil error:error];
}

+ (BOOL)touchFileAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full) return NO;
    NSString *parent = [full stringByDeletingLastPathComponent];
    [[NSFileManager defaultManager] createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:nil];
    if ([[NSFileManager defaultManager] fileExistsAtPath:full]) return YES;
    return [[NSData data] writeToFile:full options:NSDataWritingAtomic error:error];
}

+ (BOOL)renameVirtualPath:(NSString *)virtualPath toName:(NSString *)newName error:(NSError *_Nullable *_Nullable)error {
    if (!newName.length || [newName containsString:@"/"]) return NO;
    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full || [full isEqualToString:[self documentsRoot]]) return NO;
    NSString *dest = [[full stringByDeletingLastPathComponent] stringByAppendingPathComponent:newName];
    return [[NSFileManager defaultManager] moveItemAtPath:full toPath:dest error:error];
}

+ (nullable NSString *)readTextAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full) return nil;
    return [NSString stringWithContentsOfFile:full encoding:NSUTF8StringEncoding error:error];
}

+ (BOOL)writeText:(NSString *)text toVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSString *full = [self resolveDocumentsPath:virtualPath];
    if (!full) return NO;
    return [text writeToFile:full atomically:YES encoding:NSUTF8StringEncoding error:error];
}

+ (NSString *)uniqueDestinationPath:(NSString *)dir name:(NSString *)name {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *candidate = [dir stringByAppendingPathComponent:name];
    if (![fm fileExistsAtPath:candidate]) return candidate;
    NSString *ext = name.pathExtension;
    NSString *stem = name.stringByDeletingPathExtension;
    int i = 2;
    while (YES) {
        NSString *alt = ext.length
            ? [NSString stringWithFormat:@"%@ (%d).%@", stem, i++, ext]
            : [NSString stringWithFormat:@"%@ (%d)", stem, i++];
        candidate = [dir stringByAppendingPathComponent:alt];
        if (![fm fileExistsAtPath:candidate]) return candidate;
    }
}

+ (BOOL)copyVirtualPaths:(NSArray<NSString *> *)sources toDir:(NSString *)destDir move:(BOOL)move error:(NSError *_Nullable *_Nullable)error {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL destIsPhotos = [EWFPhotoBridge isPhotosPath:destDir];

    if (destIsPhotos) {
        for (NSString *src in sources) {
            if ([EWFPhotoBridge isPhotosPath:src]) continue;
            NSString *full = [self resolveDocumentsPath:src];
            if (!full) continue;
            BOOL ok = [[EWFPhotoBridge shared] saveFileToPhotos:[NSURL fileURLWithPath:full] albumVirtualPath:destDir error:error];
            if (!ok) return NO;
            if (move) [fm removeItemAtPath:full error:nil];
        }
        return YES;
    }

    NSString *destFull = [self resolveDocumentsPath:destDir];
    if (!destFull) return NO;
    [fm createDirectoryAtPath:destFull withIntermediateDirectories:YES attributes:nil error:nil];

    for (NSString *src in sources) {
        if ([EWFPhotoBridge isPhotosPath:src]) {
            NSURL *tmp = [[EWFPhotoBridge shared] exportOriginalToTempFileForVirtualPath:src error:error];
            if (!tmp) return NO;
            NSString *target = [self uniqueDestinationPath:destFull name:src.lastPathComponent];
            BOOL ok = [fm moveItemAtURL:tmp toURL:[NSURL fileURLWithPath:target] error:error];
            if (!ok) { [fm removeItemAtURL:tmp error:nil]; return NO; }
            if (move) {
                [[EWFPhotoBridge shared] deleteVirtualPaths:@[src] error:nil];
            }
        } else {
            NSString *srcFull = [self resolveDocumentsPath:src];
            if (!srcFull) continue;
            NSString *target = [self uniqueDestinationPath:destFull name:srcFull.lastPathComponent];
            BOOL ok = move
                ? [fm moveItemAtPath:srcFull toPath:target error:error]
                : [fm copyItemAtPath:srcFull toPath:target error:error];
            if (!ok) return NO;
        }
    }
    return YES;
}

+ (BOOL)deleteVirtualPaths:(NSArray<NSString *> *)paths error:(NSError *_Nullable *_Nullable)error {
    NSMutableArray<NSString *> *photoPaths = [NSMutableArray array];
    NSFileManager *fm = [NSFileManager defaultManager];

    for (NSString *p in paths) {
        if ([EWFPhotoBridge isPhotosPath:p]) {
            [photoPaths addObject:p];
        } else {
            NSString *full = [self resolveDocumentsPath:p];
            if (full && ![full isEqualToString:[self documentsRoot]]) {
                if (![fm removeItemAtPath:full error:error]) return NO;
            }
        }
    }
    if (photoPaths.count > 0) {
        return [[EWFPhotoBridge shared] deleteVirtualPaths:photoPaths error:error];
    }
    return YES;
}

+ (NSArray<NSDictionary<NSString *, id> *> *)searchQuery:(NSString *)query root:(nullable NSString *)rootPath {
    if (!query.length) return @[];
    if ([EWFPhotoBridge isPhotosPath:rootPath]) {
        return [[EWFPhotoBridge shared] searchPhotosWithQuery:query];
    }

    NSString *startDir = [self resolveDocumentsPath:rootPath];
    if (!startDir) return @[];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDirectoryEnumerator<NSString *> *en = [fm enumeratorAtPath:startDir];
    NSString *q = query.lowercaseString;
    NSMutableArray *hits = [NSMutableArray array];

    for (NSString *rel in en) {
        if ([rel.lastPathComponent.lowercaseString containsString:q]) {
            NSString *full = [startDir stringByAppendingPathComponent:rel];
            BOOL isDir = NO;
            [fm fileExistsAtPath:full isDirectory:&isDir];
            NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
            NSDate *mod = attrs[NSFileModificationDate];
            [hits addObject:@{
                @"name": full.lastPathComponent,
                @"path": [self virtualPathFromDocumentsFile:full],
                @"isDir": @(isDir),
                @"size": @(isDir ? 0 : [attrs fileSize]),
                @"mtime": @(mod ? (int64_t)([mod timeIntervalSince1970] * 1000.0) : 0),
                @"ext": isDir ? @"" : (full.pathExtension.lowercaseString ?: @""),
                @"isPhotos": @NO
            }];
            if (hits.count >= 250) break;
        }
    }
    return hits;
}

+ (NSString *)categoryForExtension:(NSString *)ext {
    NSString *e = ext.lowercaseString;
    if ([@[@"jpg", @"jpeg", @"png", @"heic", @"heif", @"gif", @"webp", @"raw", @"dng"] containsObject:e]) return @"photos";
    if ([@[@"mp4", @"mov", @"m4v", @"mkv", @"avi", @"3gp", @"webm"] containsObject:e]) return @"videos";
    if ([@[@"mp3", @"m4a", @"aac", @"flac", @"wav", @"ogg", @"opus"] containsObject:e]) return @"audio";
    if ([@[@"pdf", @"doc", @"docx", @"xls", @"xlsx", @"ppt", @"pptx", @"txt", @"md", @"csv", @"rtf"] containsObject:e]) return @"docs";
    if ([@[@"zip", @"rar", @"7z", @"tar", @"gz", @"ipa", @"apk"] containsObject:e]) return @"archives";
    return @"other";
}

+ (NSDictionary<NSString *, id> *)buildSunburstNodeForDir:(NSString *)dir
                                                     depth:(int)depth
                                                categories:(NSMutableDictionary<NSString *, NSNumber *> *)cats
                                                  topFiles:(NSMutableArray<NSDictionary *> *)topFiles {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray<NSString *> *names = [fm contentsOfDirectoryAtPath:dir error:nil];
    uint64_t total = 0;
    NSMutableArray<NSDictionary *> *children = [NSMutableArray array];

    for (NSString *name in names) {
        if ([name isEqualToString:@".DS_Store"]) continue;
        NSString *full = [dir stringByAppendingPathComponent:name];
        BOOL isDir = NO;
        [fm fileExistsAtPath:full isDirectory:&isDir];
        NSString *vp = [self virtualPathFromDocumentsFile:full];

        if (isDir) {
            NSDictionary *sub = [self buildSunburstNodeForDir:full depth:depth + 1 categories:cats topFiles:topFiles];
            uint64_t subSize = [sub[@"size"] unsignedLongLongValue];
            total += subSize;
            if (depth < 2 && subSize > 0) {
                [children addObject:sub];
            }
        } else {
            NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
            uint64_t sz = [attrs fileSize];
            total += sz;
            NSString *cat = [self categoryForExtension:name.pathExtension];
            cats[cat] = @([cats[cat] unsignedLongLongValue] + sz);
            [topFiles addObject:@{
                @"name": name,
                @"path": vp,
                @"size": @(sz),
                @"ext": name.pathExtension.lowercaseString ?: @"",
                @"isPhotos": @NO
            }];
            if (depth < 2 && sz > 0) {
                [children addObject:@{
                    @"name": name,
                    @"path": vp,
                    @"size": @(sz),
                    @"children": @[]
                }];
            }
        }
    }

    [children sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"size"] compare:a[@"size"]];
    }];
    if (children.count > 12) {
        children = [[children subarrayWithRange:NSMakeRange(0, 12)] mutableCopy];
    }

    NSString *vp = [self virtualPathFromDocumentsFile:dir];
    return @{
        @"name": vp.length ? dir.lastPathComponent : [EWFI18n tr:@"vol_documents"],
        @"path": vp,
        @"size": @(total),
        @"children": children
    };
}

+ (NSDictionary<NSString *, id> *)analyzeStorageAtRoot:(nullable NSString *)rootPath {
    if ([EWFPhotoBridge isPhotosPath:rootPath]) {
        return [[EWFPhotoBridge shared] analyzePhotosStorage];
    }
    NSString *dir = [self resolveDocumentsPath:rootPath] ?: [self documentsRoot];
    NSMutableDictionary<NSString *, NSNumber *> *cats = [NSMutableDictionary dictionary];
    NSMutableArray<NSDictionary *> *topFiles = [NSMutableArray array];
    NSDictionary *tree = [self buildSunburstNodeForDir:dir depth:0 categories:cats topFiles:topFiles];

    [topFiles sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"size"] compare:a[@"size"]];
    }];
    if (topFiles.count > 25) {
        topFiles = [[topFiles subarrayWithRange:NSMakeRange(0, 25)] mutableCopy];
    }

    return @{
        @"total": tree[@"size"],
        @"categories": cats,
        @"children": tree[@"children"],
        @"topFiles": topFiles
    };
}

@end
