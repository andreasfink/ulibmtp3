//
//  UMRpcMessage_InsertMTP3Request.h
//  ulibmtp3
//
//  Created by Andreas Fink on 27.11.2026.
//


#import <ulib/ulib.h>
#import <ulibmtp3/UMMTP3LogPacket.h>

@class UMMTP3LogPacket;

typedef enum UMRpcMessage_InsertMTP3RequestTAG
{
    UMRpcMessage_InsertMTP3RequestTAG_PACKET = 1,
}UMRpcMessage_InsertMTP3RequestTAG;

@interface UMRpcMessage_InsertMTP3Request : UMRpcMessage
{
    UMMTP3LogPacket *_packet;
}

@property(readwrite,atomic,strong)  UMMTP3LogPacket *packet;

@end

