//
//  UMRpcMessage_InsertMTP3Response.h
//  ulibmtp3
//
//  Created by Andreas Fink on 27.11.2026.
//

#import <ulib/ulib.h>

typedef enum UMRpcMessage_InsertMTP3ResponseTAG
{
    UMRpcMessage_InsertMTP3ResponseTAG_REASON = 1,
} UMRpcMessage_InsertMTP3ResponseTAG;

@interface UMRpcMessage_InsertMTP3Response : UMRpcMessage
{
    NSString *_reason;
}

@property(readwrite,strong,atomic)  NSString *reason;

@end

