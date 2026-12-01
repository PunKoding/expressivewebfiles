#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface EWFFileOps : NSObject

+ (NSString *)documentsRoot;
+ (void)ensureDocumentsReady;

+ (nullable NSString *)resolveDocumentsPath:(nullable NSString *)virtualPath;
+ (NSString *)virtualPathFromDocumentsFile:(NSString *)absPath;

+ (NSArray<NSDictionary<NSString *, id> *> *)volumesInfo;
+ (NSArray<NSDictionary<NSString *, id> *> *)listEntriesAtVirtualPath:(nullable NSString *)virtualPath;
+ (nullable NSDictionary<NSString *, id> *)infoForVirtualPath:(NSString *)virtualPath includeHashes:(BOOL)hashes;

+ (BOOL)makeDirectoryAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)touchFileAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)renameVirtualPath:(NSString *)virtualPath toName:(NSString *)newName error:(NSError *_Nullable *_Nullable)error;

+ (nullable NSString *)readTextAtVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)writeText:(NSString *)text toVirtualPath:(NSString *)virtualPath error:(NSError *_Nullable *_Nullable)error;

+ (BOOL)copyVirtualPaths:(NSArray<NSString *> *)sources toDir:(NSString *)destDir move:(BOOL)move error:(NSError *_Nullable *_Nullable)error;
+ (BOOL)deleteVirtualPaths:(NSArray<NSString *> *)paths error:(NSError *_Nullable *_Nullable)error;

+ (NSArray<NSDictionary<NSString *, id> *> *)searchQuery:(NSString *)query root:(nullable NSString *)rootPath;
+ (NSDictionary<NSString *, id> *)analyzeStorageAtRoot:(nullable NSString *)rootPath;

+ (NSString *)mimeTypeForExtension:(NSString *)ext;

@end

NS_ASSUME_NONNULL_END
