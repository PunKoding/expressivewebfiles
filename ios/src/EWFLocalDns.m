#import "EWFLocalDns.h"
#import "EWFStats.h"
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <sys/socket.h>
#include <net/if.h>
#include <unistd.h>

@interface EWFLocalDns () <NSNetServiceDelegate> {
    NSNetService *_bonjourService;
    int _mdnsSock;
    volatile BOOL _running;
    NSString *_hostname;
    NSString *_ip;
}
@end

@implementation EWFLocalDns

+ (instancetype)shared {
    static EWFLocalDns *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [EWFLocalDns new];
    });
    return inst;
}

+ (NSString *)localWiFiIPv4 {
    NSString *best = @"127.0.0.1";
    struct ifaddrs *ifaddr = NULL;
    if (getifaddrs(&ifaddr) != 0) return best;

    for (struct ifaddrs *ifa = ifaddr; ifa != NULL; ifa = ifa->ifa_next) {
        if (!ifa->ifa_addr || ifa->ifa_addr->sa_family != AF_INET) continue;
        NSString *name = [NSString stringWithUTF8String:ifa->ifa_name];
        struct sockaddr_in *sa = (struct sockaddr_in *)ifa->ifa_addr;
        char buf[INET_ADDRSTRLEN] = {0};
        inet_ntop(AF_INET, &sa->sin_addr, buf, sizeof(buf));
        NSString *ip = [NSString stringWithUTF8String:buf];
        if ([ip hasPrefix:@"127."]) continue;
        if ([name isEqualToString:@"en0"]) { best = ip; break; } // Wi-Fi iOS
        if ([name hasPrefix:@"en"] || [name hasPrefix:@"bridge"]) { best = ip; }
    }
    freeifaddrs(ifaddr);
    return best;
}

- (NSString *)resolvedHostname {
    return _hostname ?: @"iphone.files.local";
}

- (void)startWithPort:(uint16_t)port {
    [self stop];
    _running = YES;
    _ip = [EWFLocalDns localWiFiIPv4];
    _hostname = @"iphone.files.local";

    [EWFStats shared].hostIP = _ip;
    [EWFStats shared].mdnsHost = _hostname;

    // 1. Publicar servicio Bonjour oficial (funciona siempre en iOS con NSLocalNetworkUsageDescription)
    dispatch_async(dispatch_get_main_queue(), ^{
        self->_bonjourService = [[NSNetService alloc] initWithDomain:@"local."
                                                                type:@"_http._tcp."
                                                                name:@"iphone.files"
                                                                port:(int)port];
        self->_bonjourService.delegate = self;
        [self->_bonjourService publish];
    });

    // 2. Responder consultas multicast DNS (224.0.0.251:5353) para iphone.files.local
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        [self runMdnsLoop];
    });
}

- (void)stop {
    _running = NO;
    if (_mdnsSock >= 0) {
        close(_mdnsSock);
        _mdnsSock = -1;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [self->_bonjourService stop];
        self->_bonjourService = nil;
    });
}

- (void)runMdnsLoop {
    int sock = socket(AF_INET, SOCK_DGRAM, 0);
    if (sock < 0) return;

    int reuse = 1;
    setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));
    setsockopt(sock, SOL_SOCKET, SO_REUSEPORT, &reuse, sizeof(reuse));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons(5353);
    addr.sin_addr.s_addr = htonl(INADDR_ANY);

    if (bind(sock, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(sock);
        return;
    }

    struct ip_mreq mreq;
    mreq.imr_multiaddr.s_addr = inet_addr("224.0.0.251");
    mreq.imr_interface.s_addr = htonl(INADDR_ANY);
    if (setsockopt(sock, IPPROTO_IP, IP_ADD_MEMBERSHIP, &mreq, sizeof(mreq)) < 0) {
        close(sock);
        return;
    }

    _mdnsSock = sock;
    uint8_t buf[1500];
    while (_running) {
        struct sockaddr_in from;
        socklen_t flen = sizeof(from);
        ssize_t n = recvfrom(sock, buf, sizeof(buf), 0, (struct sockaddr *)&from, &flen);
        if (n <= 12) {
            if (n < 0) break;
            continue;
        }
        // Solo procesar consultas (QR bit == 0)
        if (buf[2] & 0x80) continue;
        NSString *qname = [self parseQName:buf len:(NSUInteger)n offset:12];
        if (!qname) continue;
        NSString *low = qname.lowercaseString;
        if ([low isEqualToString:_hostname] || [low isEqualToString:[_hostname stringByAppendingString:@"."]]) {
            NSData *resp = [self buildARecordResponseForHost:_hostname ip:_ip];
            if (resp) {
                struct sockaddr_in mcast;
                memset(&mcast, 0, sizeof(mcast));
                mcast.sin_family = AF_INET;
                mcast.sin_port = htons(5353);
                mcast.sin_addr.s_addr = inet_addr("224.0.0.251");
                sendto(sock, resp.bytes, resp.length, 0, (struct sockaddr *)&mcast, sizeof(mcast));
            }
        }
    }
    if (sock >= 0) close(sock);
    _mdnsSock = -1;
}

- (nullable NSString *)parseQName:(const uint8_t *)pkt len:(NSUInteger)len offset:(NSUInteger)off {
    NSMutableArray<NSString *> *labels = [NSMutableArray array];
    NSUInteger i = off;
    while (i < len) {
        uint8_t l = pkt[i++];
        if (l == 0) break;
        if ((l & 0xC0) == 0xC0 || i + l > len) return nil;
        NSString *part = [[NSString alloc] initWithBytes:(pkt + i) length:l encoding:NSUTF8StringEncoding];
        if (part) [labels addObject:part];
        i += l;
    }
    return labels.count ? [labels componentsJoinedByString:@"."] : nil;
}

- (nullable NSData *)buildARecordResponseForHost:(NSString *)host ip:(NSString *)ipStr {
    struct in_addr inAddr;
    if (inet_pton(AF_INET, ipStr.UTF8String, &inAddr) != 1) return nil;

    NSMutableData *d = [NSMutableData data];
    // DNS Header: ID=0, Flags=0x8400 (Response + Authoritative), QD=0, AN=1, NS=0, AR=0
    uint8_t hdr[12] = {0, 0, 0x84, 0x00, 0, 0, 0, 1, 0, 0, 0, 0};
    [d appendBytes:hdr length:12];

    for (NSString *label in [host componentsSeparatedByString:@"."]) {
        if (!label.length) continue;
        NSData *ld = [label dataUsingEncoding:NSUTF8StringEncoding];
        uint8_t l = (uint8_t)MIN((NSUInteger)63, ld.length);
        [d appendBytes:&l length:1];
        [d appendBytes:ld.bytes length:l];
    }
    uint8_t zero = 0;
    [d appendBytes:&zero length:1];

    // Type A (1), Class IN + cache-flush (0x8001), TTL=120, RDLength=4
    uint8_t rr[10] = {0, 1, 0x80, 0x01, 0, 0, 0, 120, 0, 4};
    [d appendBytes:rr length:10];
    [d appendBytes:&inAddr.s_addr length:4];
    return d;
}

@end
