//
//  UMRpcMessage_InsertMTP3Request.m
//  ulibmtp3
//
//  Created by Andreas Fink on 27.11.2026.
//

#import <ulibmtp3/UMRpcMessage_InsertMTP3Request.h>
#import <ulibmtp3/UMMTP3LogPacket.h>
#import <ulibmtp3/UMMTP3RpcMessageTypes.h>

#import <ulib/UMRpcMacros.h>

@implementation UMRpcMessage_InsertMTP3Request

- (UMRpcMessage_InsertMTP3Request *)init
{
    self = [super init];
    if(self)
    {
        _command = @(UMRpcMessageType_INSERT_MTP3_REQUEST);
        _flags = @(0);
    }
    return self;
}

- (NSString *) objectName
{
    return @"UMRpcMessage_InsertMTP3Request";
}

- (id)objectValue
{
    UMSynchronizedSortedDictionary *dict = [super objectValue];
    UMSynchronizedSortedDictionary *pdict = [[UMSynchronizedSortedDictionary alloc]init];
    DAPPEND_STRING(@"packet",_packet,pdict)
    dict[@"payload"] = pdict;
    return dict;
}

- (void) processBeforeEncode
{
    NSMutableArray *a = [[NSMutableArray alloc]init];
    APPEND_OBJECT(UMRpcMessage_InsertMTP3RequestTAG_PACKET,_packet,a)
    _payload = [[UMASN1Sequence alloc]initWithValues:a];
    [super processBeforeEncode];
}

- (UMRpcMessage_InsertMTP3Request *) processAfterDecodeWithContext:(id)context
{
    [super processAfterDecodeWithContext:context];
    
    int pos = 0;
    UMASN1Object *payload = [[UMASN1Sequence alloc]initWithASN1Object:_payload context:context];
    UMASN1Object *o = [payload getObjectAtPosition:pos++];
    while(o)
    {
        CHECK_OBJECT(UMRpcMessage_InsertMTP3RequestTAG_PACKET, _packet, o,UMMTP3LogPacket)
        o = [payload getObjectAtPosition:pos++];
    }
    return self;
}


@end

