#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSNotificationName const EWFStatsDidUpdateNotification;

@interface EWFTransferItem : NSObject
@property (nonatomic, copy) NSString *transferId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *direction; // @"download" | @"upload" | @"zip"
@property (nonatomic, assign) uint64_t bytesDone;
@property (nonatomic, assign) uint64_t totalBytes;
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) BOOL cancelled;
@property (nonatomic, strong) NSDate *startedAt;
@end

@interface EWFStats : NSObject

+ (instancetype)shared;

@property (atomic, assign) BOOL serverRunning;
@property (atomic, assign) uint16_t port;
@property (atomic, copy) NSString *hostIP;
@property (atomic, copy) NSString *mdnsHost;
@property (atomic, copy) NSString *authPassword;

@property (atomic, assign, readonly) uint64_t rxBytesPerSec;
@property (atomic, assign, readonly) uint64_t txBytesPerSec;
@property (atomic, assign, readonly) uint64_t totalRxBytes;
@property (atomic, assign, readonly) uint64_t totalTxBytes;

- (NSArray<NSNumber *> *)rxHistory;
- (NSArray<NSNumber *> *)txHistory;

- (void)addRxBytes:(uint64_t)bytes;
- (void)addTxBytes:(uint64_t)bytes;
- (void)tickSample;

- (EWFTransferItem *)beginTransfer:(NSString *)name direction:(NSString *)direction totalBytes:(uint64_t)total;
- (void)updateTransfer:(NSString *)transferId done:(uint64_t)done;
- (void)finishTransfer:(NSString *)transferId;
- (void)cancelTransfer:(NSString *)transferId;
- (BOOL)isTransferCancelled:(NSString *)transferId;

- (NSArray<EWFTransferItem *> *)activeTransfersSnapshot;
- (NSArray<EWFTransferItem *> *)recentTransfersSnapshot;

// Auth tokens
- (BOOL)isAuthEnabled;
- (BOOL)validateToken:(nullable NSString *)token;
- (NSString *)issueSessionToken;
- (void)revokeToken:(NSString *)token;

// Mark for deletion basket (Storage tab & API parity)
- (NSArray<NSString *> *)markedPathsSnapshot;
- (BOOL)isPathMarked:(NSString *)virtualPath;
- (void)toggleMarkPath:(NSString *)virtualPath;
- (void)unmarkPath:(NSString *)virtualPath;
- (void)clearMarkedPaths;

@end

NS_ASSUME_NONNULL_END
