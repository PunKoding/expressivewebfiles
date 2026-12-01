#import "EWFStats.h"

NSNotificationName const EWFStatsDidUpdateNotification = @"EWFStatsDidUpdateNotification";

@implementation EWFTransferItem
@end

@interface EWFStats () {
    dispatch_queue_t _lockQueue;
    uint64_t _rxWindow;
    uint64_t _txWindow;
    uint64_t _rxRate;
    uint64_t _txRate;
    uint64_t _totalRx;
    uint64_t _totalTx;
    NSMutableArray<NSNumber *> *_rxHist;
    NSMutableArray<NSNumber *> *_txHist;
    NSMutableDictionary<NSString *, EWFTransferItem *> *_active;
    NSMutableArray<EWFTransferItem *> *_recent;
    NSMutableSet<NSString *> *_tokens;
    NSMutableOrderedSet<NSString *> *_markedPaths;
}
@end

@implementation EWFStats

+ (instancetype)shared {
    static EWFStats *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[EWFStats alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _lockQueue = dispatch_queue_create("com.fotospixel.ewf.stats", DISPATCH_QUEUE_SERIAL);
        _port = 8080;
        _hostIP = @"127.0.0.1";
        _mdnsHost = @"iphone.files.local";
        _authPassword = [[NSUserDefaults standardUserDefaults] stringForKey:@"ewf_auth_password"] ?: @"";
        _rxHist = [NSMutableArray arrayWithCapacity:60];
        _txHist = [NSMutableArray arrayWithCapacity:60];
        for (int i = 0; i < 60; i++) {
            [_rxHist addObject:@0];
            [_txHist addObject:@0];
        }
        _active = [NSMutableDictionary dictionary];
        _recent = [NSMutableArray array];
        _tokens = [NSMutableSet set];
        _markedPaths = [NSMutableOrderedSet orderedSet];
    }
    return self;
}

- (uint64_t)rxBytesPerSec {
    __block uint64_t v = 0;
    dispatch_sync(_lockQueue, ^{ v = self->_rxRate; });
    return v;
}

- (uint64_t)txBytesPerSec {
    __block uint64_t v = 0;
    dispatch_sync(_lockQueue, ^{ v = self->_txRate; });
    return v;
}

- (uint64_t)totalRxBytes {
    __block uint64_t v = 0;
    dispatch_sync(_lockQueue, ^{ v = self->_totalRx; });
    return v;
}

- (uint64_t)totalTxBytes {
    __block uint64_t v = 0;
    dispatch_sync(_lockQueue, ^{ v = self->_totalTx; });
    return v;
}

- (void)addRxBytes:(uint64_t)bytes {
    dispatch_async(_lockQueue, ^{
        self->_rxWindow += bytes;
        self->_totalRx += bytes;
    });
}

- (void)addTxBytes:(uint64_t)bytes {
    dispatch_async(_lockQueue, ^{
        self->_txWindow += bytes;
        self->_totalTx += bytes;
    });
}

- (void)tickSample {
    dispatch_sync(_lockQueue, ^{
        self->_rxRate = self->_rxWindow;
        self->_txRate = self->_txWindow;
        self->_rxWindow = 0;
        self->_txWindow = 0;

        [self->_rxHist addObject:@(self->_rxRate)];
        if (self->_rxHist.count > 60) [self->_rxHist removeObjectAtIndex:0];

        [self->_txHist addObject:@(self->_txRate)];
        if (self->_txHist.count > 60) [self->_txHist removeObjectAtIndex:0];
    });
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:self];
    });
}

- (NSArray<NSNumber *> *)rxHistory {
    __block NSArray *copy = nil;
    dispatch_sync(_lockQueue, ^{ copy = [self->_rxHist copy]; });
    return copy;
}

- (NSArray<NSNumber *> *)txHistory {
    __block NSArray *copy = nil;
    dispatch_sync(_lockQueue, ^{ copy = [self->_txHist copy]; });
    return copy;
}

- (EWFTransferItem *)beginTransfer:(NSString *)name direction:(NSString *)direction totalBytes:(uint64_t)total {
    EWFTransferItem *item = [EWFTransferItem new];
    item.transferId = [NSUUID UUID].UUIDString;
    item.name = name ?: @"archivo";
    item.direction = direction ?: @"download";
    item.totalBytes = total;
    item.bytesDone = 0;
    item.active = YES;
    item.startedAt = [NSDate date];
    dispatch_sync(_lockQueue, ^{
        self->_active[item.transferId] = item;
    });
    return item;
}

- (void)updateTransfer:(NSString *)transferId done:(uint64_t)done {
    if (!transferId) return;
    dispatch_async(_lockQueue, ^{
        EWFTransferItem *item = self->_active[transferId];
        if (item) {
            item.bytesDone = done;
        }
    });
}

- (void)finishTransfer:(NSString *)transferId {
    if (!transferId) return;
    dispatch_sync(_lockQueue, ^{
        EWFTransferItem *item = self->_active[transferId];
        if (item) {
            item.active = NO;
            [self->_active removeObjectForKey:transferId];
            [self->_recent insertObject:item atIndex:0];
            if (self->_recent.count > 40) {
                [self->_recent removeLastObject];
            }
        }
    });
}

- (void)cancelTransfer:(NSString *)transferId {
    if (!transferId) return;
    dispatch_sync(_lockQueue, ^{
        EWFTransferItem *item = self->_active[transferId];
        if (item) {
            item.cancelled = YES;
            item.active = NO;
            [self->_active removeObjectForKey:transferId];
            [self->_recent insertObject:item atIndex:0];
        }
    });
}

- (BOOL)isTransferCancelled:(NSString *)transferId {
    if (!transferId) return NO;
    __block BOOL c = NO;
    dispatch_sync(_lockQueue, ^{
        c = self->_active[transferId].cancelled;
    });
    return c;
}

- (NSArray<EWFTransferItem *> *)activeTransfersSnapshot {
    __block NSArray *arr = nil;
    dispatch_sync(_lockQueue, ^{ arr = self->_active.allValues; });
    return arr;
}

- (NSArray<EWFTransferItem *> *)recentTransfersSnapshot {
    __block NSArray *arr = nil;
    dispatch_sync(_lockQueue, ^{ arr = [self->_recent copy]; });
    return arr;
}

- (BOOL)isAuthEnabled {
    return self.authPassword.length > 0;
}

- (BOOL)validateToken:(nullable NSString *)token {
    if (![self isAuthEnabled]) return YES;
    if (token.length == 0) return NO;
    __block BOOL ok = NO;
    dispatch_sync(_lockQueue, ^{ ok = [self->_tokens containsObject:token]; });
    return ok;
}

- (NSString *)issueSessionToken {
    NSString *tok = [[NSUUID UUID].UUIDString stringByReplacingOccurrencesOfString:@"-" withString:@""];
    dispatch_sync(_lockQueue, ^{
        [self->_tokens addObject:tok];
    });
    return tok;
}

- (void)revokeToken:(NSString *)token {
    if (!token) return;
    dispatch_sync(_lockQueue, ^{ [self->_tokens removeObject:token]; });
}

- (NSArray<NSString *> *)markedPathsSnapshot {
    __block NSArray *arr = nil;
    dispatch_sync(_lockQueue, ^{ arr = [self->_markedPaths.array copy]; });
    return arr;
}

- (BOOL)isPathMarked:(NSString *)virtualPath {
    if (!virtualPath) return NO;
    __block BOOL m = NO;
    dispatch_sync(_lockQueue, ^{ m = [self->_markedPaths containsObject:virtualPath]; });
    return m;
}

- (void)toggleMarkPath:(NSString *)virtualPath {
    if (!virtualPath.length) return;
    dispatch_sync(_lockQueue, ^{
        if ([self->_markedPaths containsObject:virtualPath]) {
            [self->_markedPaths removeObject:virtualPath];
        } else {
            [self->_markedPaths addObject:virtualPath];
        }
    });
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:self];
    });
}

- (void)unmarkPath:(NSString *)virtualPath {
    if (!virtualPath.length) return;
    dispatch_sync(_lockQueue, ^{ [self->_markedPaths removeObject:virtualPath]; });
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:self];
    });
}

- (void)clearMarkedPaths {
    dispatch_sync(_lockQueue, ^{ [self->_markedPaths removeAllObjects]; });
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:EWFStatsDidUpdateNotification object:self];
    });
}

@end
