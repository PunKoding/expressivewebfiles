#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFZipper : NSObject

+ (BOOL)streamZipForVirtualPaths:(NSArray<NSString *> *)virtualPaths
                              toFd:(int)fd
                        transferId:(nullable NSString *)transferId;

+ (BOOL)createZipAtVirtualPath:(NSString *)destZipVirtualPath
                fromVirtualPaths:(NSArray<NSString *> *)sources
                           error:(NSError *_Nullable *_Nullable)error;

+ (nullable NSArray<NSDictionary<NSString *, id> *> *)listZipEntriesAtVirtualPath:(NSString *)zipVirtualPath
                                                                            error:(NSError *_Nullable *_Nullable)error;

+ (BOOL)extractZipAtVirtualPath:(NSString *)zipVirtualPath
                     toVirtualDir:(nullable NSString *)destVirtualDir
                            error:(NSError *_Nullable *_Nullable)error;

@end

NS_ASSUME_NONNULL_END
