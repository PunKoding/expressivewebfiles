#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const EWFPhotosRootPrefix; // @"@photos"

@interface EWFPhotoBridge : NSObject

+ (instancetype)shared;

- (PHAuthorizationStatus)authorizationStatus;
- (BOOL)isAuthorized;
- (void)requestAuthorizationWithCompletion:(void (^)(BOOL granted))completion;

+ (BOOL)isPhotosPath:(nullable NSString *)virtualPath;
- (NSArray<NSDictionary<NSString *, id> *> *)listEntriesAtVirtualPath:(NSString *)virtualPath;
- (nullable PHAsset *)assetForVirtualPath:(NSString *)virtualPath outFilename:(NSString *_Nullable *_Nullable)outName;
- (nullable PHAssetCollection *)albumForVirtualPath:(NSString *)virtualPath;

- (nullable NSDictionary<NSString *, id> *)infoForVirtualPath:(NSString *)virtualPath;
- (nullable NSData *)thumbnailDataForVirtualPath:(NSString *)virtualPath size:(CGFloat)px;
- (nullable NSURL *)exportOriginalToTempFileForVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
- (uint64_t)assetFileSize:(PHAsset *)asset;

- (BOOL)saveFileToPhotos:(NSURL *)localFileURL albumVirtualPath:(nullable NSString *)albumVPath error:(NSError *_Nullable *_Nullable)error;
- (BOOL)deleteVirtualPaths:(NSArray<NSString *> *)virtualPaths error:(NSError *_Nullable *_Nullable)error;
- (NSArray<NSDictionary<NSString *, id> *> *)searchPhotosWithQuery:(NSString *)query;

- (NSDictionary<NSString *, id> *)analyzePhotosStorage;

// Administracion avanzada estilo app Fotos de iOS
- (void)requestThumbnailImageForAsset:(PHAsset *)asset targetSize:(CGSize)sz completion:(void (^)(UIImage *_Nullable img))completion;
- (void)requestFullImageForVirtualPath:(NSString *)virtualPath targetSize:(CGSize)sz completion:(void (^)(UIImage *_Nullable img))completion;
- (void)requestPlayerItemForVirtualPath:(NSString *)virtualPath completion:(void (^)(AVPlayerItem *_Nullable item))completion;
- (BOOL)setFavorite:(BOOL)favorite forVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
- (BOOL)createAlbumNamed:(NSString *)title error:(NSError *_Nullable *_Nullable)error;
- (BOOL)addVirtualPaths:(NSArray<NSString *> *)virtualPaths toAlbumPath:(NSString *)albumVirtualPath error:(NSError *_Nullable *_Nullable)error;
- (BOOL)duplicateVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
- (NSDictionary<NSString *, id> *)detailedExifMetadataForVirtualPath:(NSString *)virtualPath;

@end

NS_ASSUME_NONNULL_END
