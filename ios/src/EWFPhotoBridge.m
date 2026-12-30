#import "EWFPhotoBridge.h"
#import "EWFI18n.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <ImageIO/ImageIO.h>

NSString *const EWFPhotosRootPrefix = @"@photos";

@interface EWFPhotoBridge () {
    dispatch_queue_t _cacheQueue;
    // Mapeo: albumFolderName -> PHAssetCollection.localIdentifier (o @"ALL")
    NSMutableDictionary<NSString *, NSString *> *_albumFolderToId;
    // Mapeo: virtualPath (@photos/<album>/<filename>) -> PHAsset.localIdentifier
    NSMutableDictionary<NSString *, NSString *> *_pathToAssetId;
    NSCache<NSString *, NSData *> *_thumbCache;
}
@end

@implementation EWFPhotoBridge

+ (instancetype)shared {
    static EWFPhotoBridge *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[EWFPhotoBridge alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _cacheQueue = dispatch_queue_create("com.fotospixel.ewf.photobridge", DISPATCH_QUEUE_SERIAL);
        _albumFolderToId = [NSMutableDictionary dictionary];
        _pathToAssetId = [NSMutableDictionary dictionary];
        _thumbCache = [[NSCache alloc] init];
        _thumbCache.countLimit = 400;
        _thumbCache.totalCostLimit = 32 * 1024 * 1024;
    }
    return self;
}

- (PHAuthorizationStatus)authorizationStatus {
    return [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelReadWrite];
}

- (BOOL)isAuthorized {
    PHAuthorizationStatus st = [self authorizationStatus];
    return (st == PHAuthorizationStatusAuthorized || st == PHAuthorizationStatusLimited);
}

- (void)requestAuthorizationWithCompletion:(void (^)(BOOL granted))completion {
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelReadWrite handler:^(PHAuthorizationStatus status) {
        BOOL ok = (status == PHAuthorizationStatusAuthorized || status == PHAuthorizationStatusLimited);
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(ok); });
        }
    }];
}

+ (BOOL)isPhotosPath:(nullable NSString *)virtualPath {
    if (!virtualPath.length) return NO;
    return [virtualPath isEqualToString:EWFPhotosRootPrefix] ||
           [virtualPath hasPrefix:@"@photos/"];
}

+ (NSString *)sanitizeName:(NSString *)raw {
    if (!raw.length) return @"Album";
    NSMutableString *out = [NSMutableString stringWithCapacity:raw.length];
    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/\\:?*\"<>|\n\r\t"];
    for (NSUInteger i = 0; i < raw.length; i++) {
        unichar c = [raw characterAtIndex:i];
        [out appendString:[bad characterIsMember:c] ? @"_" : [NSString stringWithCharacters:&c length:1]];
    }
    return out.length ? out : @"Album";
}

- (NSArray<NSDictionary<NSString *, id> *> *)buildAlbums {
    NSMutableArray<NSDictionary<NSString *, id> *> *result = [NSMutableArray array];
    NSMutableSet<NSString *> *usedNames = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSString *> *folderMap = [NSMutableDictionary dictionary];

    // 1. Todas las fotos (Recientes)
    PHFetchOptions *allOpts = [PHFetchOptions new];
    PHFetchResult<PHAsset *> *allAssets = [PHAsset fetchAssetsWithOptions:allOpts];
    NSString *recentsName = [EWFPhotoBridge sanitizeName:[EWFI18n tr:@"photos_all"]];
    [usedNames addObject:recentsName];
    folderMap[recentsName] = @"ALL";
    [result addObject:@{
        @"name": recentsName,
        @"path": [NSString stringWithFormat:@"@photos/%@", recentsName],
        @"isDir": @YES,
        @"size": @(0),
        @"count": @(allAssets.count),
        @"mtime": @(0),
        @"ext": @"",
        @"isPhotos": @YES,
        @"isUserAlbum": @NO,
        @"coverAssetId": allAssets.lastObject.localIdentifier ?: @""
    }];

    // 2. Smart albums utiles: Favoritos, Videos, Capturas
    NSArray<NSNumber *> *smartSubtypes = @[
        @(PHAssetCollectionSubtypeSmartAlbumFavorites),
        @(PHAssetCollectionSubtypeSmartAlbumVideos),
        @(PHAssetCollectionSubtypeSmartAlbumScreenshots)
    ];
    for (NSNumber *sub in smartSubtypes) {
        PHFetchResult<PHAssetCollection *> *cols = [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeSmartAlbum
                                                                                          subtype:sub.integerValue
                                                                                          options:nil];
        for (PHAssetCollection *col in cols) {
            PHFetchResult<PHAsset *> *items = [PHAsset fetchAssetsInAssetCollection:col options:nil];
            if (items.count == 0) continue;
            NSString *base = [EWFPhotoBridge sanitizeName:col.localizedTitle ?: @"Smart"];
            NSString *name = base;
            int idx = 2;
            while ([usedNames containsObject:name]) {
                name = [NSString stringWithFormat:@"%@ (%d)", base, idx++];
            }
            [usedNames addObject:name];
            folderMap[name] = col.localIdentifier;
            [result addObject:@{
                @"name": name,
                @"path": [NSString stringWithFormat:@"@photos/%@", name],
                @"isDir": @YES,
                @"size": @(0),
                @"count": @(items.count),
                @"mtime": @(0),
                @"ext": @"",
                @"isPhotos": @YES,
                @"isUserAlbum": @NO,
                @"coverAssetId": items.lastObject.localIdentifier ?: @""
            }];
        }
    }

    // 3. Albumes creados por el usuario
    PHFetchResult<PHAssetCollection *> *userCols = [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                                                          subtype:PHAssetCollectionSubtypeAlbumRegular
                                                                                          options:nil];
    for (PHAssetCollection *col in userCols) {
        PHFetchResult<PHAsset *> *items = [PHAsset fetchAssetsInAssetCollection:col options:nil];
        NSString *base = [EWFPhotoBridge sanitizeName:col.localizedTitle ?: @"Album"];
        NSString *name = base;
        int idx = 2;
        while ([usedNames containsObject:name]) {
            name = [NSString stringWithFormat:@"%@ (%d)", base, idx++];
        }
        [usedNames addObject:name];
        folderMap[name] = col.localIdentifier;
        [result addObject:@{
            @"name": name,
            @"path": [NSString stringWithFormat:@"@photos/%@", name],
            @"isDir": @YES,
            @"size": @(0),
            @"count": @(items.count),
            @"mtime": @(0),
            @"ext": @"",
            @"isPhotos": @YES,
            @"isUserAlbum": @YES,
            @"coverAssetId": items.lastObject.localIdentifier ?: @""
        }];
    }

    dispatch_sync(_cacheQueue, ^{
        [self->_albumFolderToId removeAllObjects];
        [self->_albumFolderToId addEntriesFromDictionary:folderMap];
    });

    return result;
}

- (PHFetchResult<PHAsset *> *)fetchAssetsForAlbumFolder:(NSString *)albumFolder {
    if (!_albumFolderToId[albumFolder]) {
        [self buildAlbums];
    }
    __block NSString *colId = nil;
    dispatch_sync(_cacheQueue, ^{ colId = self->_albumFolderToId[albumFolder]; });

    PHFetchOptions *opts = [PHFetchOptions new];
    opts.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];

    if (!colId || [colId isEqualToString:@"ALL"]) {
        return [PHAsset fetchAssetsWithOptions:opts];
    }
    PHFetchResult<PHAssetCollection *> *cols = [PHAssetCollection fetchAssetCollectionsWithLocalIdentifiers:@[colId] options:nil];
    PHAssetCollection *col = cols.firstObject;
    if (!col) return [PHAsset fetchAssetsWithOptions:opts];
    return [PHAsset fetchAssetsInAssetCollection:col options:opts];
}

- (nullable PHAssetCollection *)albumForVirtualPath:(NSString *)virtualPath {
    if (![EWFPhotoBridge isPhotosPath:virtualPath]) return nil;
    NSArray<NSString *> *parts = [virtualPath componentsSeparatedByString:@"/"];
    if (parts.count < 2) return nil;
    NSString *albumFolder = parts[1];
    if (!_albumFolderToId[albumFolder]) [self buildAlbums];
    __block NSString *colId = nil;
    dispatch_sync(_cacheQueue, ^{ colId = self->_albumFolderToId[albumFolder]; });
    if (!colId || [colId isEqualToString:@"ALL"]) return nil;
    return [PHAssetCollection fetchAssetCollectionsWithLocalIdentifiers:@[colId] options:nil].firstObject;
}

- (NSString *)primaryFilenameForAsset:(PHAsset *)asset {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    for (PHAssetResource *res in resources) {
        if (res.type == PHAssetResourceTypePhoto ||
            res.type == PHAssetResourceTypeVideo ||
            res.type == PHAssetResourceTypeFullSizePhoto ||
            res.type == PHAssetResourceTypeFullSizeVideo) {
            if (res.originalFilename.length) return [EWFPhotoBridge sanitizeName:res.originalFilename];
        }
    }
    if (resources.firstObject.originalFilename.length) {
        return [EWFPhotoBridge sanitizeName:resources.firstObject.originalFilename];
    }
    NSString *ext = (asset.mediaType == PHAssetMediaTypeVideo) ? @"MOV" : @"JPG";
    NSString *shortId = [[asset.localIdentifier componentsSeparatedByString:@"/"].firstObject substringToIndex:MIN((NSUInteger)8, asset.localIdentifier.length)];
    return [NSString stringWithFormat:@"%@_%@.%@",
            (asset.mediaType == PHAssetMediaTypeVideo ? @"VID" : @"IMG"), shortId, ext];
}

- (uint64_t)assetFileSize:(PHAsset *)asset {
    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    uint64_t total = 0;
    for (PHAssetResource *res in resources) {
        if (res.type == PHAssetResourceTypePhoto ||
            res.type == PHAssetResourceTypeVideo ||
            res.type == PHAssetResourceTypeFullSizePhoto ||
            res.type == PHAssetResourceTypeFullSizeVideo ||
            resources.count == 1) {
            @try {
                id val = [res valueForKey:@"fileSize"];
                if ([val respondsToSelector:@selector(unsignedLongLongValue)]) {
                    total += [val unsignedLongLongValue];
                }
            } @catch (__unused NSException *ex) {}
        }
    }
    if (total > 0) return total;
    // Fallback estimado si PhotoKit omite fileSize para un elemento iCloud
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        return (uint64_t)(MAX(1.0, asset.duration) * 1800000.0);
    }
    uint64_t px = (uint64_t)asset.pixelWidth * (uint64_t)asset.pixelHeight;
    return MAX(120000ULL, px / 3ULL);
}

- (NSArray<NSDictionary<NSString *, id> *> *)listEntriesAtVirtualPath:(NSString *)virtualPath {
    if (![self isAuthorized]) return @[];
    if ([virtualPath isEqualToString:EWFPhotosRootPrefix] || [virtualPath isEqualToString:@"@photos/"]) {
        return [self buildAlbums];
    }

    NSArray<NSString *> *parts = [virtualPath componentsSeparatedByString:@"/"];
    NSString *albumFolder = parts.count >= 2 ? parts[1] : @"";
    if (!albumFolder.length) return [self buildAlbums];

    PHFetchResult<PHAsset *> *assets = [self fetchAssetsForAlbumFolder:albumFolder];
    NSMutableArray<NSDictionary<NSString *, id> *> *items = [NSMutableArray arrayWithCapacity:assets.count];
    NSMutableSet<NSString *> *usedNames = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSString *> *pathMap = [NSMutableDictionary dictionaryWithCapacity:assets.count];

    for (PHAsset *asset in assets) {
        NSString *baseName = [self primaryFilenameForAsset:asset];
        NSString *name = baseName;
        if ([usedNames containsObject:name]) {
            NSString *ext = baseName.pathExtension;
            NSString *stem = baseName.stringByDeletingPathExtension;
            NSString *shortId = [[asset.localIdentifier componentsSeparatedByString:@"/"].firstObject substringToIndex:MIN((NSUInteger)4, asset.localIdentifier.length)];
            name = ext.length ? [NSString stringWithFormat:@"%@_%@.%@", stem, shortId, ext] : [NSString stringWithFormat:@"%@_%@", stem, shortId];
            int c = 2;
            while ([usedNames containsObject:name]) {
                name = ext.length ? [NSString stringWithFormat:@"%@_%@_%d.%@", stem, shortId, c++, ext] : [NSString stringWithFormat:@"%@_%@_%d", stem, shortId, c++];
            }
        }
        [usedNames addObject:name];
        NSString *vpath = [NSString stringWithFormat:@"@photos/%@/%@", albumFolder, name];
        pathMap[vpath] = asset.localIdentifier;

        uint64_t size = [self assetFileSize:asset];
        int64_t mtime = asset.creationDate ? (int64_t)([asset.creationDate timeIntervalSince1970] * 1000.0) : 0;
        [items addObject:@{
            @"name": name,
            @"path": vpath,
            @"isDir": @NO,
            @"size": @(size),
            @"mtime": @(mtime),
            @"ext": name.pathExtension.lowercaseString ?: @"",
            @"isPhotos": @YES,
            @"mediaType": (asset.mediaType == PHAssetMediaTypeVideo ? @"video" : @"image"),
            @"width": @(asset.pixelWidth),
            @"height": @(asset.pixelHeight),
            @"duration": @(asset.duration),
            @"favorite": @(asset.favorite),
            @"assetId": asset.localIdentifier ?: @""
        }];
    }

    dispatch_sync(_cacheQueue, ^{
        [self->_pathToAssetId addEntriesFromDictionary:pathMap];
    });

    return items;
}

- (nullable PHAsset *)assetForVirtualPath:(NSString *)virtualPath outFilename:(NSString *_Nullable *_Nullable)outName {
    if (![EWFPhotoBridge isPhotosPath:virtualPath] || ![self isAuthorized]) return nil;
    __block NSString *assetId = nil;
    dispatch_sync(_cacheQueue, ^{ assetId = self->_pathToAssetId[virtualPath]; });

    if (!assetId) {
        NSArray<NSString *> *parts = [virtualPath componentsSeparatedByString:@"/"];
        if (parts.count >= 3) {
            NSString *albumPath = [NSString stringWithFormat:@"@photos/%@", parts[1]];
            [self listEntriesAtVirtualPath:albumPath];
            dispatch_sync(_cacheQueue, ^{ assetId = self->_pathToAssetId[virtualPath]; });
        }
    }
    if (!assetId) return nil;
    if (outName) *outName = virtualPath.lastPathComponent;
    return [PHAsset fetchAssetsWithLocalIdentifiers:@[assetId] options:nil].firstObject;
}

- (nullable NSDictionary<NSString *, id> *)infoForVirtualPath:(NSString *)virtualPath {
    NSString *name = nil;
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:&name];
    if (!asset) return nil;
    uint64_t size = [self assetFileSize:asset];
    int64_t mtime = asset.creationDate ? (int64_t)([asset.creationDate timeIntervalSince1970] * 1000.0) : 0;
    return @{
        @"name": name ?: virtualPath.lastPathComponent,
        @"path": virtualPath,
        @"isDir": @NO,
        @"size": @(size),
        @"mtime": @(mtime),
        @"ext": (name ?: @"").pathExtension.lowercaseString ?: @"",
        @"isPhotos": @YES,
        @"width": @(asset.pixelWidth),
        @"height": @(asset.pixelHeight),
        @"duration": @(asset.duration),
        @"mediaType": (asset.mediaType == PHAssetMediaTypeVideo ? @"video" : @"image")
    };
}

- (nullable NSData *)thumbnailDataForVirtualPath:(NSString *)virtualPath size:(CGFloat)px {
    NSString *cacheKey = [NSString stringWithFormat:@"%@_%.0f", virtualPath, px];
    NSData *cached = [_thumbCache objectForKey:cacheKey];
    if (cached) return cached;

    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:nil];
    if (!asset) return nil;

    __block NSData *outData = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    PHImageRequestOptions *opts = [PHImageRequestOptions new];
    opts.networkAccessAllowed = YES;
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    opts.resizeMode = PHImageRequestOptionsResizeModeFast;
    opts.synchronous = NO;

    [[PHImageManager defaultManager] requestImageForAsset:asset
                                               targetSize:CGSizeMake(px, px)
                                              contentMode:PHImageContentModeAspectFill
                                                  options:opts
                                            resultHandler:^(UIImage * _Nullable result, NSDictionary * _Nullable info) {
        if (result) {
            outData = UIImageJPEGRepresentation(result, 0.78);
        }
        dispatch_semaphore_signal(sem);
    }];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8 * NSEC_PER_SEC)));

    if (outData) {
        [_thumbCache setObject:outData forKey:cacheKey cost:outData.length];
    }
    return outData;
}

- (nullable NSURL *)exportOriginalToTempFileForVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSString *name = nil;
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:&name];
    if (!asset) {
        if (error) *error = [NSError errorWithDomain:@"EWFPhotoBridge" code:404 userInfo:@{NSLocalizedDescriptionKey: @"Foto no encontrada"}];
        return nil;
    }

    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    PHAssetResource *chosen = nil;
    for (PHAssetResource *r in resources) {
        if (asset.mediaType == PHAssetMediaTypeVideo &&
            (r.type == PHAssetResourceTypeVideo || r.type == PHAssetResourceTypeFullSizeVideo)) {
            chosen = r; break;
        }
        if (asset.mediaType == PHAssetMediaTypeImage &&
            (r.type == PHAssetResourceTypePhoto || r.type == PHAssetResourceTypeFullSizePhoto)) {
            chosen = r; break;
        }
    }
    if (!chosen) chosen = resources.firstObject;
    if (!chosen) {
        if (error) *error = [NSError errorWithDomain:@"EWFPhotoBridge" code:404 userInfo:@{NSLocalizedDescriptionKey: @"Recurso vacío"}];
        return nil;
    }

    NSString *tmpName = [NSString stringWithFormat:@"ewf_%@_%@", [NSUUID UUID].UUIDString, name ?: @"photo.bin"];
    NSURL *tmpURL = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:tmpName]];
    [[NSFileManager defaultManager] removeItemAtURL:tmpURL error:nil];

    __block NSError *writeErr = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    PHAssetResourceRequestOptions *opts = [PHAssetResourceRequestOptions new];
    opts.networkAccessAllowed = YES;

    [[PHAssetResourceManager defaultManager] writeDataForAssetResource:chosen
                                                                toFile:tmpURL
                                                               options:opts
                                                     completionHandler:^(NSError * _Nullable err) {
        writeErr = err;
        dispatch_semaphore_signal(sem);
    }];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(120 * NSEC_PER_SEC)));

    if (writeErr) {
        [[NSFileManager defaultManager] removeItemAtURL:tmpURL error:nil];
        if (error) *error = writeErr;
        return nil;
    }
    return tmpURL;
}

- (BOOL)saveFileToPhotos:(NSURL *)localFileURL albumVirtualPath:(nullable NSString *)albumVPath error:(NSError *_Nullable *_Nullable)error {
    if (![self isAuthorized]) {
        if (error) *error = [NSError errorWithDomain:@"EWFPhotoBridge" code:403 userInfo:@{NSLocalizedDescriptionKey: @"Sin permiso de Fotos"}];
        return NO;
    }

    NSString *ext = localFileURL.pathExtension.lowercaseString;
    BOOL isVideo = [@[@"mov", @"mp4", @"m4v", @"3gp", @"avi"] containsObject:ext];
    PHAssetCollection *targetAlbum = albumVPath ? [self albumForVirtualPath:albumVPath] : nil;

    return [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        PHAssetChangeRequest *req = isVideo
            ? [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:localFileURL]
            : [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:localFileURL];
        if (targetAlbum && [targetAlbum canPerformEditOperation:PHCollectionEditOperationAddContent] && req.placeholderForCreatedAsset) {
            PHAssetCollectionChangeRequest *colReq = [PHAssetCollectionChangeRequest changeRequestForAssetCollection:targetAlbum];
            [colReq addAssets:@[req.placeholderForCreatedAsset]];
        }
    } error:error];
}

- (BOOL)deleteVirtualPaths:(NSArray<NSString *> *)virtualPaths error:(NSError *_Nullable *_Nullable)error {
    if (![self isAuthorized]) return NO;
    NSMutableArray<PHAsset *> *assets = [NSMutableArray array];
    for (NSString *vp in virtualPaths) {
        PHAsset *a = [self assetForVirtualPath:vp outFilename:nil];
        if (a) [assets addObject:a];
    }
    if (assets.count == 0) return NO;
    return [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        [PHAssetChangeRequest deleteAssets:assets];
    } error:error];
}

- (NSArray<NSDictionary<NSString *, id> *> *)searchPhotosWithQuery:(NSString *)query {
    if (![self isAuthorized] || !query.length) return @[];
    NSString *recentsName = [EWFPhotoBridge sanitizeName:[EWFI18n tr:@"photos_all"]];
    NSArray<NSDictionary<NSString *, id> *> *all = [self listEntriesAtVirtualPath:[NSString stringWithFormat:@"@photos/%@", recentsName]];
    NSString *q = query.lowercaseString;
    NSMutableArray *hits = [NSMutableArray array];
    for (NSDictionary *item in all) {
        if ([item[@"name"] lowercaseString].length && [[item[@"name"] lowercaseString] containsString:q]) {
            [hits addObject:item];
            if (hits.count >= 250) break;
        }
    }
    return hits;
}

- (NSDictionary<NSString *, id> *)analyzePhotosStorage {
    if (![self isAuthorized]) {
        return @{@"total": @0, @"categories": @{}, @"children": @[], @"albums": @[], @"topFiles": @[]};
    }

    [self buildAlbums];
    __block NSMutableDictionary<NSString *, NSString *> *idToFolder = [NSMutableDictionary dictionary];
    dispatch_sync(_cacheQueue, ^{
        [self->_albumFolderToId enumerateKeysAndObjectsUsingBlock:^(NSString *folder, NSString *colId, BOOL *stop) {
            if (!idToFolder[colId]) idToFolder[colId] = folder;
        }];
    });

    NSString *recentsName = [EWFPhotoBridge sanitizeName:[EWFI18n tr:@"photos_all"]];
    NSString *recentsPath = [NSString stringWithFormat:@"@photos/%@", recentsName];

    PHFetchOptions *allOpts = [PHFetchOptions new];
    allOpts.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    PHFetchResult<PHAsset *> *allAssets = [PHAsset fetchAssetsWithOptions:allOpts];

    uint64_t total = 0;
    uint64_t imagesBytes = 0;
    uint64_t videosBytes = 0;
    NSMutableDictionary<NSString *, NSDictionary<NSString *, id> *> *metaById = [NSMutableDictionary dictionaryWithCapacity:allAssets.count];
    NSMutableArray<NSDictionary<NSString *, id> *> *allList = [NSMutableArray arrayWithCapacity:allAssets.count];
    NSMutableDictionary<NSString *, NSString *> *pathMap = [NSMutableDictionary dictionary];

    for (PHAsset *asset in allAssets) {
        NSString *aid = asset.localIdentifier ?: @"";
        if (!aid.length) continue;
        uint64_t sz = [self assetFileSize:asset];
        NSString *fname = [self primaryFilenameForAsset:asset];
        int64_t mtime = asset.creationDate ? (int64_t)([asset.creationDate timeIntervalSince1970] * 1000.0) : 0;
        NSString *mtype = (asset.mediaType == PHAssetMediaTypeVideo) ? @"video" : @"image";

        total += sz;
        if (asset.mediaType == PHAssetMediaTypeVideo) videosBytes += sz;
        else imagesBytes += sz;

        NSDictionary *meta = @{
            @"assetId": aid,
            @"baseName": fname,
            @"size": @(sz),
            @"mtime": @(mtime),
            @"ext": fname.pathExtension.lowercaseString ?: @"",
            @"mediaType": mtype
        };
        metaById[aid] = meta;

        NSString *defaultVPath = [NSString stringWithFormat:@"%@/%@", recentsPath, fname];
        pathMap[defaultVPath] = aid;
        [allList addObject:@{
            @"name": fname,
            @"path": defaultVPath,
            @"isDir": @NO,
            @"size": @(sz),
            @"mtime": @(mtime),
            @"ext": fname.pathExtension.lowercaseString ?: @"",
            @"isPhotos": @YES,
            @"mediaType": mtype,
            @"assetId": aid
        }];
    }

    NSMutableArray<NSDictionary<NSString *, id> *> *sortedAll = [allList mutableCopy];
    [sortedAll sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"size"] compare:a[@"size"]];
    }];
    NSArray *topFiles = [sortedAll subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)25, sortedAll.count))];

    NSMutableSet<NSString *> *assignedIds = [NSMutableSet set];
    NSMutableArray<NSDictionary<NSString *, id> *> *albumNodes = [NSMutableArray array];

    NSDictionary<NSString *, id> * _Nullable (^buildBucket)(NSString *, NSString *, PHFetchResult<PHAsset *> *, BOOL) =
    ^NSDictionary<NSString *, id> * _Nullable (NSString *albumTitle, NSString *folderName, PHFetchResult<PHAsset *> *assets, BOOL onlyUnassigned) {
        NSMutableArray<NSDictionary<NSString *, id> *> *albumItems = [NSMutableArray array];
        NSMutableSet<NSString *> *usedNames = [NSMutableSet set];
        uint64_t albumSize = 0;

        for (PHAsset *asset in assets) {
            NSString *aid = asset.localIdentifier ?: @"";
            if (!aid.length) continue;
            if (onlyUnassigned && [assignedIds containsObject:aid]) continue;
            NSDictionary *meta = metaById[aid];
            if (!meta) continue;

            NSString *baseName = meta[@"baseName"];
            NSString *name = baseName;
            if ([usedNames containsObject:name]) {
                NSString *ext = baseName.pathExtension;
                NSString *stem = baseName.stringByDeletingPathExtension;
                NSString *shortId = [[aid componentsSeparatedByString:@"/"].firstObject substringToIndex:MIN((NSUInteger)4, aid.length)];
                name = ext.length ? [NSString stringWithFormat:@"%@_%@.%@", stem, shortId, ext] : [NSString stringWithFormat:@"%@_%@", stem, shortId];
                int c = 2;
                while ([usedNames containsObject:name]) {
                    name = ext.length ? [NSString stringWithFormat:@"%@_%@_%d.%@", stem, shortId, c++, ext] : [NSString stringWithFormat:@"%@_%@_%d", stem, shortId, c++];
                }
            }
            [usedNames addObject:name];

            NSString *vpath = [NSString stringWithFormat:@"@photos/%@/%@", folderName, name];
            pathMap[vpath] = aid;
            uint64_t sz = [meta[@"size"] unsignedLongLongValue];
            albumSize += sz;
            [assignedIds addObject:aid];

            [albumItems addObject:@{
                @"name": baseName,
                @"path": vpath,
                @"isDir": @NO,
                @"size": @(sz),
                @"mtime": meta[@"mtime"],
                @"ext": meta[@"ext"],
                @"isPhotos": @YES,
                @"mediaType": meta[@"mediaType"],
                @"assetId": aid
            }];
        }

        if (albumItems.count == 0) return nil;
        [albumItems sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [b[@"size"] compare:a[@"size"]];
        }];
        NSArray *topChildren = [albumItems subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)25, albumItems.count))];
        return @{
            @"name": albumTitle,
            @"path": [NSString stringWithFormat:@"@photos/%@", folderName],
            @"size": @(albumSize),
            @"count": @(albumItems.count),
            @"isAlbum": @YES,
            @"children": topChildren,
            @"items": albumItems
        };
    };

    // 1. Todos los albumes de usuario
    PHFetchResult<PHAssetCollection *> *userAlbums = [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                                                              subtype:PHAssetCollectionSubtypeAny
                                                                                              options:nil];
    for (PHAssetCollection *col in userAlbums) {
        PHFetchResult<PHAsset *> *assets = [PHAsset fetchAssetsInAssetCollection:col options:nil];
        if (assets.count == 0) continue;
        NSString *title = col.localizedTitle.length ? col.localizedTitle : @"Álbum";
        NSString *folder = idToFolder[col.localIdentifier] ?: recentsName;
        NSDictionary *bucket = buildBucket(title, folder, assets, NO);
        if (bucket) [albumNodes addObject:bucket];
    }

    // 2. Smart Albums para elementos restantes sin album propio
    NSArray<NSNumber *> *smartSubtypes = @[
        @(PHAssetCollectionSubtypeSmartAlbumScreenshots),
        @(PHAssetCollectionSubtypeSmartAlbumVideos),
        @(PHAssetCollectionSubtypeSmartAlbumFavorites),
        @(PHAssetCollectionSubtypeSmartAlbumSelfPortraits),
        @(PHAssetCollectionSubtypeSmartAlbumPanoramas)
    ];
    for (NSNumber *sub in smartSubtypes) {
        PHFetchResult<PHAssetCollection *> *cols = [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeSmartAlbum
                                                                                          subtype:sub.integerValue
                                                                                          options:nil];
        for (PHAssetCollection *col in cols) {
            PHFetchResult<PHAsset *> *assets = [PHAsset fetchAssetsInAssetCollection:col options:nil];
            if (assets.count == 0) continue;
            NSString *title = col.localizedTitle.length ? col.localizedTitle : @"Álbum";
            NSString *folder = idToFolder[col.localIdentifier] ?: recentsName;
            NSDictionary *bucket = buildBucket(title, folder, assets, YES);
            if (bucket) [albumNodes addObject:bucket];
        }
    }

    // 3. Fotos restantes sin album ("Recientes (Sin álbum)")
    NSMutableArray<NSDictionary<NSString *, id> *> *unassignedItems = [NSMutableArray array];
    uint64_t unassignedSize = 0;
    for (NSDictionary *item in sortedAll) {
        NSString *aid = item[@"assetId"];
        if (aid.length && ![assignedIds containsObject:aid]) {
            [unassignedItems addObject:item];
            unassignedSize += [item[@"size"] unsignedLongLongValue];
        }
    }
    if (unassignedItems.count > 0) {
        NSArray *topUnassigned = [unassignedItems subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)25, unassignedItems.count))];
        [albumNodes addObject:@{
            @"name": @"Recientes (Sin álbum)",
            @"path": recentsPath,
            @"size": @(unassignedSize),
            @"count": @(unassignedItems.count),
            @"isAlbum": @YES,
            @"children": topUnassigned,
            @"items": unassignedItems
        }];
    }

    [albumNodes sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"size"] compare:a[@"size"]];
    }];

    dispatch_sync(_cacheQueue, ^{
        [self->_pathToAssetId addEntriesFromDictionary:pathMap];
    });

    return @{
        @"total": @(total),
        @"categories": @{
            @"photos": @(imagesBytes),
            @"videos": @(videosBytes)
        },
        @"children": albumNodes,
        @"albums": albumNodes,
        @"topFiles": topFiles
    };
}

#pragma mark - Photos App Management & Media Playback

- (void)requestThumbnailImageForAsset:(PHAsset *)asset targetSize:(CGSize)sz completion:(void (^)(UIImage *_Nullable img))completion {
    if (!asset) { if (completion) completion(nil); return; }
    PHImageRequestOptions *opts = [PHImageRequestOptions new];
    opts.networkAccessAllowed = YES;
    opts.resizeMode = PHImageRequestOptionsResizeModeFast;
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
    [[PHImageManager defaultManager] requestImageForAsset:asset
                                               targetSize:sz
                                              contentMode:PHImageContentModeAspectFill
                                                  options:opts
                                            resultHandler:^(UIImage * _Nullable result, NSDictionary * _Nullable info) {
        if (completion) completion(result);
    }];
}

- (void)requestFullImageForVirtualPath:(NSString *)virtualPath targetSize:(CGSize)sz completion:(void (^)(UIImage *_Nullable img))completion {
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:nil];
    if (!asset) { if (completion) completion(nil); return; }
    PHImageRequestOptions *opts = [PHImageRequestOptions new];
    opts.networkAccessAllowed = YES;
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeHighQualityFormat;
    opts.resizeMode = PHImageRequestOptionsResizeModeExact;
    [[PHImageManager defaultManager] requestImageForAsset:asset
                                               targetSize:sz
                                              contentMode:PHImageContentModeAspectFit
                                                  options:opts
                                            resultHandler:^(UIImage * _Nullable result, NSDictionary * _Nullable info) {
        if (completion) completion(result);
    }];
}

- (void)requestPlayerItemForVirtualPath:(NSString *)virtualPath completion:(void (^)(AVPlayerItem *_Nullable item))completion {
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:nil];
    if (!asset || asset.mediaType != PHAssetMediaTypeVideo) {
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); });
        return;
    }
    PHVideoRequestOptions *opts = [PHVideoRequestOptions new];
    opts.networkAccessAllowed = YES;
    opts.deliveryMode = PHVideoRequestOptionsDeliveryModeAutomatic;
    [[PHImageManager defaultManager] requestPlayerItemForVideo:asset options:opts resultHandler:^(AVPlayerItem * _Nullable playerItem, NSDictionary * _Nullable info) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(playerItem);
        });
    }];
}

- (BOOL)setFavorite:(BOOL)favorite forVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:nil];
    if (!asset) return NO;
    return [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        PHAssetChangeRequest *req = [PHAssetChangeRequest changeRequestForAsset:asset];
        req.favorite = favorite;
    } error:error];
}

- (BOOL)createAlbumNamed:(NSString *)title error:(NSError *_Nullable *_Nullable)error {
    if (![self isAuthorized] || !title.length) return NO;
    return [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        [PHAssetCollectionChangeRequest creationRequestForAssetCollectionWithTitle:title];
    } error:error];
}

- (BOOL)addVirtualPaths:(NSArray<NSString *> *)virtualPaths toAlbumPath:(NSString *)albumVirtualPath error:(NSError *_Nullable *_Nullable)error {
    PHAssetCollection *col = [self albumForVirtualPath:albumVirtualPath];
    if (!col || ![col canPerformEditOperation:PHCollectionEditOperationAddContent]) return NO;
    NSMutableArray<PHAsset *> *assets = [NSMutableArray array];
    for (NSString *vp in virtualPaths) {
        PHAsset *a = [self assetForVirtualPath:vp outFilename:nil];
        if (a) [assets addObject:a];
    }
    if (assets.count == 0) return NO;
    return [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        PHAssetCollectionChangeRequest *req = [PHAssetCollectionChangeRequest changeRequestForAssetCollection:col];
        [req addAssets:assets];
    } error:error];
}

- (BOOL)duplicateVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error {
    NSURL *tmp = [self exportOriginalToTempFileForVirtualPath:virtualPath error:error];
    if (!tmp) return NO;
    BOOL ok = [self saveFileToPhotos:tmp albumVirtualPath:nil error:error];
    [[NSFileManager defaultManager] removeItemAtURL:tmp error:nil];
    return ok;
}

- (NSDictionary<NSString *, id> *)detailedExifMetadataForVirtualPath:(NSString *)virtualPath {
    NSString *name = nil;
    PHAsset *asset = [self assetForVirtualPath:virtualPath outFilename:&name];
    if (!asset) return @{};

    NSMutableDictionary *meta = [NSMutableDictionary dictionary];
    meta[@"name"] = name ?: virtualPath.lastPathComponent;
    meta[@"dimensions"] = [NSString stringWithFormat:@"%lu × %lu px", (unsigned long)asset.pixelWidth, (unsigned long)asset.pixelHeight];
    meta[@"size"] = [EWFI18n formatBytes:[self assetFileSize:asset]];
    meta[@"favorite"] = @(asset.favorite);
    if (asset.creationDate) {
        meta[@"date"] = [NSDateFormatter localizedStringFromDate:asset.creationDate dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterMediumStyle];
    }
    if (asset.location) {
        meta[@"location"] = [NSString stringWithFormat:@"%.5f, %.5f", asset.location.coordinate.latitude, asset.location.coordinate.longitude];
    }
    if (asset.mediaType == PHAssetMediaTypeVideo) {
        meta[@"duration"] = [NSString stringWithFormat:@"%.1f s", asset.duration];
    }

    __block NSData *imgData = nil;
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    PHImageRequestOptions *opts = [PHImageRequestOptions new];
    opts.networkAccessAllowed = NO;
    opts.version = PHImageRequestOptionsVersionCurrent;
    [[PHImageManager defaultManager] requestImageDataAndOrientationForAsset:asset options:opts resultHandler:^(NSData * _Nullable imageData, NSString * _Nullable dataUTI, CGImagePropertyOrientation orientation, NSDictionary * _Nullable info) {
        imgData = imageData;
        dispatch_semaphore_signal(sem);
    }];
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)));

    if (imgData.length) {
        CGImageSourceRef src = CGImageSourceCreateWithData((__bridge CFDataRef)imgData, NULL);
        if (src) {
            NSDictionary *props = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(src, 0, NULL));
            NSDictionary *tiff = props[(NSString *)kCGImagePropertyTIFFDictionary];
            NSDictionary *exif = props[(NSString *)kCGImagePropertyExifDictionary];
            NSString *make = tiff[(NSString *)kCGImagePropertyTIFFMake];
            NSString *model = tiff[(NSString *)kCGImagePropertyTIFFModel];
            if (model.length || make.length) {
                meta[@"camera"] = make.length ? [NSString stringWithFormat:@"%@ %@", make, model ?: @""] : model;
            }
            NSString *lens = exif[(NSString *)kCGImagePropertyExifLensModel];
            if (lens.length) meta[@"lens"] = lens;
            NSArray *iso = exif[(NSString *)kCGImagePropertyExifISOSpeedRatings];
            if (iso.count) meta[@"iso"] = [NSString stringWithFormat:@"ISO %@", iso.firstObject];
            NSNumber *fnum = exif[(NSString *)kCGImagePropertyExifFNumber];
            if (fnum) meta[@"aperture"] = [NSString stringWithFormat:@"ƒ/%.1f", fnum.doubleValue];
            NSNumber *exp = exif[(NSString *)kCGImagePropertyExifExposureTime];
            if (exp && exp.doubleValue > 0) {
                meta[@"shutter"] = exp.doubleValue < 1.0
                    ? [NSString stringWithFormat:@"1/%.0f s", 1.0 / exp.doubleValue]
                    : [NSString stringWithFormat:@"%.1f s", exp.doubleValue];
            }
            CFRelease(src);
        }
    }
    return meta;
}

@end
