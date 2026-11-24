//
//  UMMTP3PacketTracerProtocol.h
//  ulibmtp3
//
//  Created by Andreas Fink on 24.11.2026.
//


#import <ulib/ulib.h>

@class UMMTP3LogPacket;

@protocol UMMTP3PacketTracerProtocol<NSObject>
- (void)tracePacket:(UMMTP3LogPacket *)p;

@end
