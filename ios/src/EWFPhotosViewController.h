#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFPhotosViewController : UIViewController

@property (nonatomic, copy, nullable) NSString *initialAlbumPath;
@property (nonatomic, copy) void (^onRequestOpenDocumentsFolder)(void);

- (void)reloadPhotosData;
- (void)applySearchQuery:(nullable NSString *)query;

@end

@interface EWFPhotoLightboxViewController : UIViewController

- (instancetype)initWithItems:(NSArray<NSDictionary<NSString *, id> *> *)items
                 initialIndex:(NSUInteger)index;
@property (nonatomic, copy, nullable) void (^onLibraryChanged)(void);

@end

NS_ASSUME_NONNULL_END
