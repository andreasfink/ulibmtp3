//
//  UMM3UAApplicationServerProcess.m
//  ulibmtp3
//
//  Created by Andreas Fink on 24.01.17.
//  Copyright © 2017 Andreas Fink (andreas@fink.org). All rights reserved.
//

#import <ulibmtp3/UMM3UAApplicationServerProcess.h>
#import <ulibmtp3/UMM3UAApplicationServer.h>
#import <ulibmtp3/UMMTP3PointCode.h>
#import <ulibmtp3/UMMTP3Label.h>
#import <ulibmtp3/UMMTP3InstanceRoute.h>
#import <ulibmtp3/ulibmtp3_version.h>
#import <ulibmtp3/UMM3UATrafficMode.h>
#import <ulibmtp3/UMLayerMTP3.h>
#import <ulibmtp3/UMMTP3LinkSetPrometheusData.h>
#import <ulibmtp3/UMMTP3RoutingUpdateDb.h>
#import <ulibmtp3/UMM3UATcpListener.h>
#import <ulibmtp3/UMM3UATcpRegistry.h>
#import <ulibmtp3/UMM3UATcpReceiver.h>

#define M3UA_TCP_DEBUG  1


#define	M3UA_CLASS_TYPE_ERR			0x0000
#define M3UA_CLASS_TYPE_NTFY		0x0001
#define	M3UA_CLASS_TYPE_DATA		0x0101
#define M3UA_CLASS_TYPE_DUNA		0x0201
#define M3UA_CLASS_TYPE_DAVA		0x0202
#define M3UA_CLASS_TYPE_DAUD		0x0203
#define M3UA_CLASS_TYPE_SCON		0x0204
#define M3UA_CLASS_TYPE_DUPU		0x0205
#define M3UA_CLASS_TYPE_DRST		0x0206
#define M3UA_CLASS_TYPE_ASPUP		0x0301
#define M3UA_CLASS_TYPE_ASPDN		0x0302
#define M3UA_CLASS_TYPE_BEAT		0x0303
#define M3UA_CLASS_TYPE_ASPUP_ACK	0x0304
#define M3UA_CLASS_TYPE_ASPDN_ACK	0x0305
#define M3UA_CLASS_TYPE_BEAT_ACK	0x0306
#define M3UA_CLASS_TYPE_ASPAC		0x0401
#define M3UA_CLASS_TYPE_ASPIA		0x0402
#define M3UA_CLASS_TYPE_ASPAC_ACK	0x0403
#define M3UA_CLASS_TYPE_ASPIA_ACK	0x0404
#define M3UA_CLASS_TYPE_REG_REQ		0x0901
#define M3UA_CLASS_TYPE_REG_RSP		0x0902
#define M3UA_CLASS_TYPE_DEREG_REQ	0x0903
#define M3UA_CLASS_TYPE_DEREG_RSP	0x0904

#define M3UA_PARAM_INFO_STRING					0x0004
#define M3UA_PARAM_ROUTING_CONTEXT				0x0006
#define M3UA_PARAM_DIAGNOSTIC_INFORMATION		0x0007
#define M3UA_PARAM_HEARTBEAT_DATA				0x0009
#define M3UA_PARAM_TRAFFIC_MODE_TYPE			0x000b
#define M3UA_PARAM_ERROR_CODE					0x000c
#define M3UA_PARAM_STATUS						0x000d
#define M3UA_PARAM_ASP_IDENTIFIER				0x0011
#define M3UA_PARAM_AFFECTED_POINT_CODE			0x0012
#define M3UA_PARAM_CORRELATION_ID				0x0013
#define M3UA_PARAM_NETWORK_APPEARANCE			0x0200
#define M3UA_PARAM_USER_CAUSE					0x0204
#define M3UA_PARAM_CONGESTION_INDICATIONS		0x0205
#define M3UA_PARAM_CONCERNED_DESTINATION		0x0206
#define M3UA_PARAM_ROUTING_KEY					0x0207
#define M3UA_PARAM_REGISTRATION_RESULT			0x0208
#define M3UA_PARAM_DEREGISTRATION_RESULT		0x0209
#define M3UA_PARAM_LOCAL_ROUTING_KEY_IDENTIFIER 0x020a
#define M3UA_PARAM_DESTINATION_POINT_CODE		0x020b
#define M3UA_PARAM_SERVICE_INDICATORS			0x020c
#define M3UA_PARAM_ORIGINATING_POINTCODE_LIST	0x020e
#define M3UA_PARAM_CIRCUIT_RANGE				0x020f
#define M3UA_PARAM_PROTOCOL_DATA				0x0210
#define M3UA_PARAM_REGISTRATION_STATUS			0x0212
#define M3UA_PARAM_DEREGISTRATION_STATUS		0x0213

#define	SCTP_PROTOCOL_IDENTIFIER_M3UA	3

#define SOURCE_POS_DICT @{ @"file": @(__FILE__) , @"line":@(__LINE__) , @"func":@(__func__) }

#ifdef __APPLE__
#define FALLTHROUGH  __attribute__((fallthrough))
#else
#define FALLTHROUGH
#endif

static const char *m3ua_class_string(uint8_t pclass);
static const char *m3ua_type_string(uint8_t pclass,uint8_t ptype);
static const char *m3ua_param_name(uint16_t param_type);
static const char *get_sctp_status_string(UMSocketStatus status);

static const char *m3ua_class_string(uint8_t pclass)
{
    switch(pclass)
    {
        case 0:
            return "MGMT (Management)";
        case 1:
            return "Transfer";
        case 2:
            return "SSNM (SS7 Signalling Network Management)";
        case 3:
            return "ASPSM (ASP State Maintenance)";
        case 4:
            return "ASPTM (ASP Traffic Maintenance)";
        case 9:
            return "RKM (Routing Key Management)";
    }
    return "Reserved";
}

static const char *m3ua_type_string(uint8_t pclass,uint8_t ptype)
{
    uint16_t	classtype;

    classtype = (pclass << 8) | ptype;

    switch(classtype)
    {
        case M3UA_CLASS_TYPE_ERR: /* management */
            return "ERR";
        case M3UA_CLASS_TYPE_NTFY:
            return "NTFY";
        case M3UA_CLASS_TYPE_DATA:
            return "DATA";
        case M3UA_CLASS_TYPE_DUNA:
            return "DUNA";
        case M3UA_CLASS_TYPE_DAVA:
            return "DAVA";
        case M3UA_CLASS_TYPE_DAUD:
            return "DAUD";
        case M3UA_CLASS_TYPE_SCON:
            return "SCON";
        case M3UA_CLASS_TYPE_DUPU:
            return "DUPU";
        case M3UA_CLASS_TYPE_DRST:
            return "DRST";
        case M3UA_CLASS_TYPE_ASPUP:
            return "ASPUP";
        case M3UA_CLASS_TYPE_ASPDN:
            return "ASPDN";
        case M3UA_CLASS_TYPE_BEAT:
            return "BEAT";
        case M3UA_CLASS_TYPE_ASPUP_ACK:
            return "ASPUP_ACK";
        case M3UA_CLASS_TYPE_ASPDN_ACK:
            return "ASPDN_ACK";
        case M3UA_CLASS_TYPE_ASPAC:
            return "ASPAC";
        case M3UA_CLASS_TYPE_ASPIA:
            return "ASPIA";
        case M3UA_CLASS_TYPE_ASPAC_ACK:
            return "ASPAC_ACK";
        case M3UA_CLASS_TYPE_ASPIA_ACK:
            return "ASPIA_ACK";
        case M3UA_CLASS_TYPE_REG_REQ:
            return "REG_REQ";
        case M3UA_CLASS_TYPE_REG_RSP:
            return "REG_RSP";
        case M3UA_CLASS_TYPE_DEREG_REQ:
            return "DEREG_REQ";
        case M3UA_CLASS_TYPE_DEREG_RSP:
            return "DEREG_RSP";
    }
    return "Reserved";
}

static const char *m3ua_param_name(uint16_t param_type)
{
    switch(param_type)
    {
        case M3UA_PARAM_INFO_STRING:
            return "INFO_STRING";
        case M3UA_PARAM_ROUTING_CONTEXT:
            return "ROUTING_CONTEXT";
        case M3UA_PARAM_DIAGNOSTIC_INFORMATION:
            return "DIAGNOSTIC_INFORMATION";
        case M3UA_PARAM_HEARTBEAT_DATA:
            return "HEARTBEAT_DATA";
        case M3UA_PARAM_TRAFFIC_MODE_TYPE:
            return "TRAFFIC_MODE_TYPE";
        case M3UA_PARAM_ERROR_CODE:
            return "ERROR_CODE";
        case M3UA_PARAM_STATUS:
            return "STATUS";
        case M3UA_PARAM_ASP_IDENTIFIER:
            return "ASP_IDENTIFIER";
        case M3UA_PARAM_AFFECTED_POINT_CODE:
            return "AFFECTED_POINT_CODE";
        case M3UA_PARAM_CORRELATION_ID:
            return "CORRELATION_ID";
        case M3UA_PARAM_NETWORK_APPEARANCE:
            return "NETWORK_APPEARANCE";
        case M3UA_PARAM_USER_CAUSE:
            return "USER_CAUSE";
        case M3UA_PARAM_CONGESTION_INDICATIONS:
            return "CONGESTION_INDICATIONS";
        case M3UA_PARAM_CONCERNED_DESTINATION:
            return "CONCERNED_DESTINATION";
        case M3UA_PARAM_ROUTING_KEY:
            return "ROUTING_KEY";
        case M3UA_PARAM_REGISTRATION_RESULT:
            return "REGISTRATION_RESULT";
        case M3UA_PARAM_DEREGISTRATION_RESULT:
            return "DEREGISTRATION_RESULT";
        case M3UA_PARAM_LOCAL_ROUTING_KEY_IDENTIFIER:
            return "LOCAL_ROUTING_KEY_IDENTIFIER";
        case M3UA_PARAM_DESTINATION_POINT_CODE:
            return "DESTINATION_POINT_CODE";
        case M3UA_PARAM_SERVICE_INDICATORS:
            return "SERVICE_INDICATORS";
        case M3UA_PARAM_ORIGINATING_POINTCODE_LIST:
            return "ORIGINATING_POINTCODE_LIST";
        case M3UA_PARAM_CIRCUIT_RANGE:
            return "CIRCUIT_RANGE";
        case M3UA_PARAM_PROTOCOL_DATA:
            return "PROTOCOL_DATA";
        case M3UA_PARAM_REGISTRATION_STATUS:
            return "REGISTRATION_STATUS";
        case M3UA_PARAM_DEREGISTRATION_STATUS:
            return "DEREGISTRATION_STATUS";
    }
    return "unknown";
}

static const char *get_sctp_status_string(UMSocketStatus status)
{
    switch(status)
    {
        case UMSOCKET_STATUS_FOOS:
            return "UMSOCKET_STATUS_FOOS";
        case UMSOCKET_STATUS_OFF:
            return "UMSOCKET_STATUS_OFF";
        case UMSOCKET_STATUS_OOS:
            return "UMSOCKET_STATUS_OOS";
        case UMSOCKET_STATUS_IS:
            return "UMSOCKET_STATUS_IS";
        default:
            return "SCTP_UNKNOWN";
    }
}


static const char *get_tcp_status_string(UMSocketStatus status)
{
    switch(status)
    {
        case UMSOCKET_STATUS_FOOS:
            return "FOOS";
        case UMSOCKET_STATUS_OFF:
            return "OFF";
        case UMSOCKET_STATUS_OOS:
            return "OOS";
        case UMSOCKET_STATUS_IS:
            return "IS";
        default:
            return "TCP_UNKNOWN";
    }
}


@implementation UMM3UAApplicationServerProcess
- (NSString *)layerType
{
    return @"m3ua-as";
}

- (BOOL)sctp_connecting
{
    if(_m3ua_asp_status == M3UA_STATUS_OOS)
    {
        return YES;
    }
    return NO;
}

- (BOOL)sctp_up
{
    switch(_m3ua_asp_status)
    {
        case M3UA_STATUS_UNUSED:
        case M3UA_STATUS_OFF:
        case M3UA_STATUS_OOS:
            return NO;
        case M3UA_STATUS_BUSY:
        case M3UA_STATUS_INACTIVE:
        case M3UA_STATUS_IS:
            return YES;
    }
    return NO;
}

- (BOOL)up
{
    switch(_m3ua_asp_status)
    {
        case M3UA_STATUS_UNUSED:
        case M3UA_STATUS_OFF:
        case M3UA_STATUS_OOS:
        case M3UA_STATUS_BUSY: /* sctp is up but ASPUP is not yet received */
            return NO;
        case M3UA_STATUS_INACTIVE:
        case M3UA_STATUS_IS:
            return YES;
    }
    return NO;
}

- (BOOL)active
{
    switch(_m3ua_asp_status)
    {
        case M3UA_STATUS_UNUSED:
        case M3UA_STATUS_OFF:
        case M3UA_STATUS_OOS:
        case M3UA_STATUS_BUSY: /* sctp is up but ASPUP is not received */
        case M3UA_STATUS_INACTIVE:
            return NO;
        case M3UA_STATUS_IS:
            return YES;
    }
    return NO;

}

- (UMLayer *)initWithTaskQueueMulti:(UMTaskQueueMulti *)tq name:(NSString *)name
{
    NSString *s = [NSString stringWithFormat:@"m3ua-as/%@",name];
    self = [super initWithTaskQueueMulti:tq name:s];
    if(self)
    {
        _incomingStream0 = [[NSMutableData alloc]init];
        _incomingStream1 = [[NSMutableData alloc]init];
        _speedometer = [[UMThroughputCounter alloc]initWithResolutionInSeconds: 1.0 maxDuration: 1260.0];
        _submission_speed = [[UMThroughputCounter alloc]initWithResolutionInSeconds: 1.0 maxDuration: 1260.0];
        _speed_within_limit = YES;
        self.logLevel = UMLOG_MAJOR;
        _aspLock = [[UMMutex alloc]initWithName:@"m3ua-asp-lock"];
        _sctp_status = UMSOCKET_STATUS_OFF;
        _tcp_status = UMSOCKET_STATUS_OFF;
        _m3ua_asp_status = M3UA_STATUS_OFF;
        _incomingStreamLock =  [[UMMutex alloc]initWithName:@"m3ua-incomingStreamLock"];
        _houseKeepingTimer = [[UMTimer alloc]initWithTarget:self
                                                   selector:@selector(housekeeping)
                                                     object:NULL
                                                    seconds:1.1
                                                       name:@"housekeeping"
                                                    repeats:YES
                                            runInForeground:YES];
        _inboundThroughputPackets   = [[UMThroughputCounter alloc]init];
        _outboundThroughputPackets  = [[UMThroughputCounter alloc]init];
        _inboundThroughputBytes     = [[UMThroughputCounter alloc]init];
        _outboundThroughputBytes    = [[UMThroughputCounter alloc]init];

        _lastLinkUps        = [[UMM3UAApplicationServerStatusRecords alloc]init];
        _lastLinkDown       = [[UMM3UAApplicationServerStatusRecords alloc]init];
        _lastUp             = [[UMM3UAApplicationServerStatusRecords alloc]init];
        _lastDown           = [[UMM3UAApplicationServerStatusRecords alloc]init];
        _lastLinkActive     = [[UMM3UAApplicationServerStatusRecords alloc]init];
        _lastLinkInactive   = [[UMM3UAApplicationServerStatusRecords alloc]init];
    }
    return self;
}

- (void)setParam:(UMSynchronizedSortedDictionary *)p identifier:(uint16_t)param_id value:(NSData *)data
{
    p[ @(param_id)] = data;
}

- (NSData *)getParam:(UMSynchronizedSortedDictionary *)p identifier:(uint16_t)param_id
{
    return p[ @(param_id)];
}

- (uint32_t)getIntParam:(UMSynchronizedSortedDictionary *)p identifier:(uint16_t)param_id
{
    NSData *d = p[ @(param_id)];
    const uint8_t *bytes = d.bytes;

    if(d.length == 4)
    {
        uint32_t r = (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
        return r;
    }
    else if(d.length == 2)
    {
        uint32_t r =  (bytes[0] << 8) | bytes[1];
        return r;
    }
    else if(d.length == 1)
    {
        uint32_t r =  bytes[0];
        return r;
    }
    return 0;
}

- (NSNumber *)getNumberParam:(UMSynchronizedSortedDictionary *)p identifier:(uint16_t)param_id
{
    NSData *d = p[ @(param_id)];
    const uint8_t *bytes = d.bytes;

    if(d.length == 4)
    {
        uint32_t r = (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
        return @(r);
    }
    return NULL;
}

- (NSString *)paramName:(uint16_t)param_id
{
    return @(m3ua_param_name(param_id));
}

- (void)missingMandatoryParameterError:(uint16_t)param_id
{
    NSString *s = [NSString stringWithFormat:@"Mandatory Parameter missing: 0x%04d %@",param_id, [self paramName:param_id]];
    [self logMajorError:s];
}

- (void)parameterLengthError:(uint16_t)param_id
{
    NSString *s = [NSString stringWithFormat:@"Parameter length error for: 0x%04d %@",param_id, [self paramName:param_id]];
    [self logMajorError:s];
}

- (UMMTP3PointCode *)extractAffectedPointCode:(NSData *)d mask:(int *)mask
{
    NSUInteger len = d.length;
    const uint8_t *bytes = d.bytes;
    if(len != 4)
    {
        [self parameterLengthError:M3UA_PARAM_AFFECTED_POINT_CODE];
        *mask = 0;
        return NULL;
    }
    int int_pc = (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
    UMMTP3PointCode *pc = [[UMMTP3PointCode alloc]initWithPc:int_pc variant:_as.variant];
    *mask = pc.maxmask - bytes[0];
    return pc;
}

- (NSArray *)getAffectedPointcodes:(UMSynchronizedSortedDictionary *)params
{
    NSMutableArray *arr = [[NSMutableArray alloc]init];
    NSData *affpc_data = [self getParam:params identifier:M3UA_PARAM_AFFECTED_POINT_CODE];
    if((affpc_data.length  % 4 !=0) && (affpc_data.length == 0))
    {
        [self parameterLengthError:M3UA_PARAM_AFFECTED_POINT_CODE];
        return NULL;
    }
    const uint8_t *bytes = affpc_data.bytes;
    int i = 0;
    while(i < affpc_data.length)
    {
        NSData *d = [NSData dataWithBytes:&bytes[i] length:4];
        [arr addObject:d];
        i = i + 4;
    }
    return arr;
}

- (UMMTP3PointCode *)getConcernedPointcode:(UMSynchronizedSortedDictionary *)params
{
    NSData *affpc_data = [self getParam:params identifier:M3UA_PARAM_AFFECTED_POINT_CODE];
    if(affpc_data.length  != 4)
    {
        [self parameterLengthError:M3UA_PARAM_AFFECTED_POINT_CODE];
        return NULL;
    }
    const uint8_t *bytes = affpc_data.bytes;

    int int_pc = (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
    UMMTP3PointCode *pc = [[UMMTP3PointCode alloc]initWithPc:int_pc variant:_as.variant];
    return pc;
}


#pragma mark -
#pragma mark Management (MGMT) Messages (See Section 3.8)

- (void)processERR:(UMSynchronizedSortedDictionary *)params
{
    NSMutableString *msg = [[NSMutableString alloc]init];
    [msg appendString:@"M3UA-ERR:\n" ];
    for(NSNumber *key in [params allKeys])
    {
        int   code = [key intValue];
        const char *param_name = m3ua_param_name(code);
        NSData *d = [self getParam:params identifier:code];
        NSString *s;
        switch(code)
        {
            case M3UA_PARAM_ERROR_CODE:
            {
                const uint8_t *bytes = d.bytes;
                if(d.length == 4)
                {
                    int err = (bytes[3] << 0) | (bytes[2] << 8) | (bytes[1] << 16) | (bytes[0] << 24);
                    switch(err)
                    {
                        case 0x01:
                            s = @"Unsupported Version";
                            break;
                        case 0x02:
                            s = @"Not Used in M3UA";
                            break;
                        case 0x03:
                            s = @"Unsupported Message Class";
                            break;
                        case 0x04:
                            s = @"Unsupported Message Type";
                            break;
                        case 0x05:
                            s = @"Unsupported Traffic Mode Type";
                            break;
                        case 0x06:
                            s = @"Unexpected Message";
                            break;
                        case 0x07:
                            s = @"Protocol Error";
                            break;
                        case 0x08:
                            s = @"Not Used in M3UA";
                            break;
                        case 0x09:
                            s = @"Invalid Stream Identifier";
                            break;
                        case 0x10:
                            s = @"Not Used in M3UA";
                            break;
                        case 0x11:
                            s = @"Invalid Parameter Value";
                            break;
                        case 0x12:
                            s = @"Parameter Field Error";
                            break;
                         case 0x13:
                            s = @"Unexpected Parameter";
                            break;
                        case 0x14:
                            s = @"Destination Status Unknown";
                            break;
                        case 0x15:
                            s = @"Invalid Network Appearance";
                            break;
                        case 0x16:
                            s = @"Missing Parameter";
                            break;
                        case 0x17:
                            s = @"Not Used in M3UA";
                            break;
                        case 0x18:
                            s = @"Not Used in M3UA";
                            break;
                        case 0x19:
                            s = @"Invalid Routing Context";
                            break;
                        case 0x1a:
                            s = @"No Configured AS for ASP";
                            break;
                        default:
                            s = @"unknown error code";
                            break;
                    }
                    [msg appendFormat:@"\t%s: %d (%@)\n" ,param_name,err,s];
                }
                else
                {
                    [msg appendFormat:@"\t%s: %@\n" ,param_name,[d hexString]];
                }
            }
                break;
            default:
            {
                [msg appendFormat:@"\t%s: %@\n" ,param_name,d];
            }
        }
    }
    NSLog(@"%@",msg);
    [self addToLayerHistoryLog:msg];
    _lastError = msg;
}

- (void)processNTFY:(UMSynchronizedSortedDictionary *)params
{
    /* mandatory */
    NSData *status                = [self getParam:params identifier:M3UA_PARAM_STATUS];
    /* conditional */
    NSData *asp_identifier        = [self getParam:params identifier:M3UA_PARAM_ASP_IDENTIFIER];
    /* optional */
    NSData *routing_context       = [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    /* optional */
    NSData *info_string           = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"M3UA-NTFY"];
    }
    if(status.length == 8)
    {
        uint8_t *s = (uint8_t *)status.bytes;
        uint16_t    statusType = s[0] << 8 | s[1];
        uint16_t    statusInformation = s[2] << 8 | s[3];

        if(self.logLevel <= UMLOG_DEBUG)
        {
            switch(statusType)
            {
                case 1:
                    [self logDebug:@" STATUS-TYPE: AS-State_Change"];
                    break;
                case 2:
                    [self logDebug:@" STATUS-TYPE: Other"];
                    break;
                default:
                    [self logDebug:@" STATUS-TYPE: unknown value "];
                    break;
            }
            switch(statusInformation)
            {
                case 1:
                    [self logDebug:@" STATUS: RESERVED"];
                    break;
                case 2:
                    [self logDebug:@"  STATUS: AS-INACTIVE"];
                    break;
                case 3:
                    [self logDebug:@" STATUS: AS-ACTIVE"];
                    break;
                case 4:
                    [self logDebug:@" STATUS: AS-PENDING"];
                    break;
                default:
                    [self logDebug:@" STATUS: unknown value "];
                    break;
            }
        }
        if(statusType==1)
        {
            if(statusInformation ==2)
            {
                [self addToLayerHistoryLog:@"NTFY(statusInformation=2)"];
                self.m3ua_asp_status =  M3UA_STATUS_INACTIVE;
                [_as aspInactive:self reason:@"NTFY(statusInformation=2)"];

            }
            else if (statusInformation==3)
            {
                [_reopen_timer1 stop];
                [_reopen_timer2 stop];
                [_linktest_timer stop];
                if(_linktest_timer_value > 0)
                {
                    [_linktest_timer start];
                }
                self.m3ua_asp_status =  M3UA_STATUS_IS;
                [self addToLayerHistoryLog:@"NTFY(statusInformation=3)"];
                [_as aspActive:self reason:@"NTFY(statusInformation=3)"];

            }
            else if(statusInformation==4)
            {
                self.m3ua_asp_status =  M3UA_STATUS_INACTIVE;
                [_as aspPending:self reason:@"NTFY(statusInformation=4)"];
            }
        }
    }
    if((asp_identifier) &&  (self.logLevel <= UMLOG_DEBUG))
    {
        [self logDebug:[NSString stringWithFormat:@" ASP-IDENTIFIER: %@",asp_identifier.hexString]];
    }
    if((routing_context) &&  (self.logLevel <= UMLOG_DEBUG))
    {
        [self logDebug:[NSString stringWithFormat:@" ROUTING-CONTEXT: %@",routing_context.utf8String]];
    }
    if((info_string) &&  (self.logLevel <= UMLOG_DEBUG))
    {
        [self logDebug:[NSString stringWithFormat:@" INFO-STRING: %@",info_string.utf8String]];
    }
}

#pragma mark -
#pragma mark Transfer Messages (See Section 3.3)

- (void)processDATA:(UMSynchronizedSortedDictionary *)params
{
    NSNumber *network_appearance;
    NSNumber *correlation_id;
    NSData *routing_context;
    NSData *protocolData;
    int i;
    int mp;
    int si;
    UMMTP3PointCode *opc;
    UMMTP3PointCode *dpc;
    int sls = -200;
    int 	ni;
    const uint8_t *data3 = NULL;;

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"process_DATA"];
    }

    protocolData = [self getParam:params identifier:M3UA_PARAM_PROTOCOL_DATA];
    if(!protocolData)
    {
        [self missingMandatoryParameterError:M3UA_PARAM_PROTOCOL_DATA];
        return;
    }


    network_appearance	= [self getNumberParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    correlation_id		= [self getNumberParam:params identifier:M3UA_PARAM_CORRELATION_ID];
    routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"process_DATA"];
        [self logDebug:[NSString stringWithFormat: @" PDU: %@", [protocolData hexString]]];
    }
    if(protocolData.length < 12)
    {
        [self logMajorError:@"Packet too short!"];
        return;
    }

    data3 = protocolData.bytes;
    
    [_inboundThroughputPackets increaseBy:1];
    [_as.inboundThroughputPackets increaseBy:1];
    [_as.mtp3.inboundThroughputPackets increaseBy:1];
    [_inboundThroughputBytes increaseBy:(uint32_t)protocolData.length];
    [_as.inboundThroughputBytes increaseBy:(uint32_t)protocolData.length];
    [_as.mtp3.inboundThroughputBytes increaseBy:(uint32_t)protocolData.length];

    i = 0;
    /* here M3UA starts */
    uint32_t opc_int = ntohl(*(uint32_t *)&data3[i]);
    opc =     [[UMMTP3PointCode alloc]initWithPc:opc_int variant:_as.variant];
    i += 4;

    uint32_t dpc_int  = ntohl(*(uint32_t *)&data3[i]);
    i += 4;
    dpc =     [[UMMTP3PointCode alloc]initWithPc:dpc_int variant:_as.variant];

    si	= data3[i++];
    ni	= data3[i++];
    mp	= data3[i++];
    sls = data3[i++];

    if(self.logLevel <= UMLOG_DEBUG)
    {
        NSString *s = [NSString stringWithFormat:@"Originating Pointcode OPC: %@",opc.description];
        [self logDebug:s];
        s = [NSString stringWithFormat:@"Destination Pointcode DPC: %@",dpc.description];
        [self logDebug:s];
    }

    if(self.logLevel <= UMLOG_DEBUG)
    {
        switch(si)
        {
            case 0x00:
                [self logDebug:@" Service Indicator: [0x00] Signalling network management messages"];
                break;
            case 0x01:
                [self logDebug:@" Service Indicator: [0x01] Signalling network testing and maintenance messages"];
                break;
            case 0x03:
                [self logDebug:@" Service Indicator: [0x03] SCCP"];
                break;
            case 0x04:
                [self logDebug:@" Service Indicator: [0x04] TUP"];
                break;
            case 0x05:
                [self logDebug:@" Service Indicator: [0x05] ISUP"];
                break;
            case 0x06:
                [self logDebug:@" Service Indicator: [0x06] DUP (call/circuit related)"];
                break;
            case 0x07:
                [self logDebug:@" Service Indicator: [0x07] DUP (facility related)"];
                break;
            case 0x08:
                [self logDebug:@" Service Indicator: [0x08] MTP Testing User Part"];
                break;
            case 0x09:
                [self logDebug:@" Service Indicator: [0x09] Broadband ISUP"];
                break;
            case 0x0A:
                [self logDebug:@" Service Indicator: [0x0A] Satellite ISUP"];
                break;
            default:
                [self logDebug:[NSString stringWithFormat:@" Service Indicator: [0x%02x] spare",si]];
                break;
        }

        switch(ni)
        {
            case 0x00:
                [self logDebug:@" Network Indicator: [0] International"];
                break;
            case 0x01:
                [self logDebug:@" Network Indicator: [1] International spare"];
                break;
            case 0x02:
                [self logDebug:@" Network Indicator: [2] National"];
                break;
            case 0x03:
                [self logDebug:@" Network Indicator: [3] National spare"];
                break;
        }

        [self logDebug:[NSString stringWithFormat:@" Message Priority (MP): [%d]",mp]];
        [self logDebug:[NSString stringWithFormat:@" Signalling link Selector (SLS): [%d]",sls]];
    }

    UMMTP3Label *label = [[UMMTP3Label alloc]init];
    label.opc = opc;
    label.dpc = dpc;
    label.sls = sls;
    NSData *protocolData2 = [NSData dataWithBytes:&data3[i] length:protocolData.length-i];
    UMMTP3Label *translatedLabel = [_as remoteToLocalLabel:label];
    ni = [_as remoteToLocalNetworkIndicator:ni];

    switch(si)
    {
        case 0x00:
            /* Signalling network management messages */
            //[self processSignallingNetworkManagementMessages];
            break;
        case 0x01:
            /* Signalling network testing and maintenance messages */
            break;
        default:
            [_as msuIndication2:protocolData2
                         label:translatedLabel
                            si:si
                            ni:ni
                            mp:mp
                           slc:0
                          link:NULL
             networkAppearance:network_appearance
                 correlationId:correlation_id
                routingContext:routing_context];
            break;
    }
}

#pragma mark -
#pragma mark SS7 Signalling Network Management (SSNM) Messages (See Section 3.4)


- (void)processDUNA:(UMSynchronizedSortedDictionary *)params
{
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processDUNA"];
    }

    //  NSData *network_appearance	= [self getParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    //  NSData *routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    //  NSData *infoString          = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];
    NSArray *affpcs = [self getAffectedPointcodes:params];
    for (NSData *d in affpcs)
    {
        int mask = 0;
        UMMTP3PointCode *pc1 = [self extractAffectedPointCode:d mask:&mask];
        UMMTP3PointCode *pc = [_as remoteToLocalPointcode:pc1];
        UMMTP3RoutePriority p = UMMTP3RoutePriority_5;
        if(pc1.pc == _as.adjacentPointCodeTranslated.pc)
        {
            p = UMMTP3RoutePriority_1;
        }
        [_as updateRouteUnavailable:pc
                               mask:mask
                             forAsp:self
                           priority:p
                             reason:@"DUNA"];
    }
}

- (void)processDAVA:(UMSynchronizedSortedDictionary *)params
{
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processDAVA"];
    }

    //  NSData *network_appearance	= [self getParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    //  NSData *routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    //  NSData *infoString          = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];
    NSArray *affpcs = [self getAffectedPointcodes:params];
    for (NSData *d in affpcs)
    {
        int mask = 0;
        UMMTP3PointCode *pc1 = [self extractAffectedPointCode:d mask:&mask];
        UMMTP3PointCode *pc = [_as remoteToLocalPointcode:pc1];
        UMMTP3RoutePriority p = UMMTP3RoutePriority_5;
        if(pc1.pc == _as.adjacentPointCodeTranslated.pc)
        {
            p = UMMTP3RoutePriority_1;
        }
        [_as updateRouteAvailable:pc
                             mask:mask
                           forAsp:self
                         priority:p
                           reason:@"DAVA"];
    }
}


/* audit request */
- (void)processDAUD:(UMSynchronizedSortedDictionary *)params
{
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processDAUD"];
    }

    //  NSData *network_appearance	= [self getParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    //  NSData *routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    //  NSData *infoString          = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];
    NSArray *affpcs = [self getAffectedPointcodes:params];
    if(affpcs.count==0)
    {
        [self logDebug:@"processDAUD with no affected pointcodes specified"];
    }
    for (NSData *d in affpcs)
    {
        int mask = 0;
        UMMTP3PointCode *pc1 = [self extractAffectedPointCode:d mask:&mask];
        UMMTP3PointCode *pc = [_as remoteToLocalPointcode:pc1];

        pc = [_as remoteToLocalPointcode:pc];
        [self logDebug:[NSString stringWithFormat:@" affected pointcode %@",pc]];
        if(pc)
        {
            BOOL answered = NO;
            [self logDebug:[NSString stringWithFormat:@" as.localPointCode: %@",_as.localPointCode]];
            [self logDebug:[NSString stringWithFormat:@" as.mtp3.opc: %@",_as.mtp3.opc]];

            if(_as.localPointCode)
            {
                if(_as.localPointCode.integerValue == pc.integerValue)
                {
                    [self advertizePointcodeAvailable:pc mask:pc.maxmask];
                    answered=YES;
                }
            }
            else if((_as.mtp3.opc) && (!answered))
            {
                if(_as.mtp3.opc.integerValue == pc.integerValue)
                {
                    [self advertizePointcodeAvailable:_as.mtp3.opc mask:_as.mtp3.opc.maxmask];
                    answered=YES;
                }
            }

            if(answered==NO)
            {
                UMMTP3RouteStatus rstatus = [_as isRouteAvailable:pc mask:mask forAsp:self];
                if(rstatus == UMMTP3_ROUTE_ALLOWED)
                {
                    [self logDebug:@" rstatus=UMMTP3_ROUTE_ALLOWED"];
                    [self advertizePointcodeAvailable:pc mask:mask];

                }
                else if(rstatus == UMMTP3_ROUTE_PROHIBITED)
                {
                    [self logDebug:@" rstatus=UMMTP3_ROUTE_PROHIBITED"];
                    [self advertizePointcodeUnavailable:pc mask:mask];
                }
                else if(rstatus == UMMTP3_ROUTE_RESTRICTED)
                {
                    [self logDebug:@" rstatus=UMMTP3_ROUTE_RESTRICTED"];
                    [self advertizePointcodeRestricted:pc mask:mask];
                }
                else if(rstatus == UMMTP3_ROUTE_UNKNOWN)
                {
                    [self logDebug:[NSString stringWithFormat:@"    status of pointcode %@ is unknown",pc]];
                }
            }
        }
    }
}

- (void)processSCON:(UMSynchronizedSortedDictionary *)params
{
    /* Signalling Congestion */
    int sls = -200;

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processSCON"];
    }

    uint32_t network_appearance	= [self getIntParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    //  NSData *routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    //  NSData *infoString          = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];
    UMMTP3PointCode *concernedPc = [self getConcernedPointcode:params];
    uint32_t congestionIndicator  = [self getIntParam:params identifier:M3UA_PARAM_CONGESTION_INDICATIONS];

    NSArray *affpcs = [self getAffectedPointcodes:params];

    UMMTP3Label *label = [[UMMTP3Label alloc]init];
    label.opc = _adjacentPointCode;
    label.dpc = _localPointCode;
    label.sls = sls;

    for (NSData *d in affpcs)
    {
        int mask = 14;
        UMMTP3PointCode *aff_pc = [self extractAffectedPointCode:d mask:&mask];
        aff_pc = [_as remoteToLocalPointcode:aff_pc];
        if(aff_pc)
        {
            [_as m3uaCongestion:self
             affectedPointCode:aff_pc
                          mask:mask
             networkAppearance:network_appearance
            concernedPointcode:concernedPc
           congestionIndicator:congestionIndicator];
        }
    }
}

- (void)processDUPU:(UMSynchronizedSortedDictionary *)params
{
    /* Destination User Part Unavailable */
}

- (void)processDRST:(UMSynchronizedSortedDictionary *)params
{
    int sls = -200;

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processDRST"];
    }

    //  NSData *network_appearance	= [self getParam:params identifier:M3UA_PARAM_NETWORK_APPEARANCE];
    //  NSData *routing_context		= [self getParam:params identifier:M3UA_PARAM_ROUTING_CONTEXT];
    //  NSData *infoString          = [self getParam:params identifier:M3UA_PARAM_INFO_STRING];
    NSArray *affpcs = [self getAffectedPointcodes:params];

    UMMTP3Label *label = [[UMMTP3Label alloc]init];
    label.opc = _adjacentPointCode;
    label.dpc = _localPointCode;
    label.sls = sls;

    for (NSData *d in affpcs)
    {
        int mask;
        UMMTP3PointCode *pc = [self extractAffectedPointCode:d mask:&mask];
#pragma unused(pc)
        //pc = [_as remoteToLocalPointcode:pc];
        //[self processTFR:label destination:pc ni:ni mp:mp slc:0 link:NULL mask:mask];
    }
}


#pragma mark -
#pragma mark ASP State Maintenance (ASPSM) Messages (See Section 3.5)

- (void)processASPUP:(UMSynchronizedSortedDictionary *)params
{
    /* ASP Up */
    [_layerHistory addLogEntry:@"received ASPUP"];
    [self sendASPUP_ACK:NULL];
    self.m3ua_asp_status = M3UA_STATUS_INACTIVE;
    [_as aspUp:self reason:@"ASPUP received"];
}

- (void)processASPDN:(UMSynchronizedSortedDictionary *)params
{
    /* ASP Down */
    [_layerHistory addLogEntry:@"received ASPDN"];
    [self sendASPDN_ACK:NULL];
    self.m3ua_asp_status = M3UA_STATUS_BUSY;
    [_as aspDown:self reason:@"ASPDN received"];
}

- (void)processBEAT:(UMSynchronizedSortedDictionary *)params
{
    _lastBeatReceived = [NSDate date];
    [self sendBEAT_ACK:params];
}

- (void)processBEAT_ACK:(UMSynchronizedSortedDictionary *)params
{
    _lastBeatAckReceived = [NSDate date];
    _unacknowledgedBeats = 0;
}

- (void)processASPUP_ACK:(UMSynchronizedSortedDictionary *)params
{
    /* ASP Up acknlowledgment */
    [_layerHistory addLogEntry:@"received ASPUP_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processASPUP_ACK"];
    }
    self.m3ua_asp_status = M3UA_STATUS_INACTIVE;
    _aspup_received++;
    if(_standby_mode)
    {
        [self sendASPIA:NULL];
    }
    else
    {
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"processASPUP_ACK"];
            [self logDebug:@" status is now BUSY"];
        }
        UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
        pl[@(M3UA_PARAM_TRAFFIC_MODE_TYPE)] = @(_as.trafficMode);
        if(_as.send_aspac)
        {
            [self sendASPAC:pl];
        }
    }
}

- (void)processASPDN_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received ASPDN_ACK"];
    self.m3ua_asp_status = M3UA_STATUS_BUSY;
    /* ASP Down acknlowledgment */
}

#pragma mark -
#pragma mark ASP Traffic Maintenance (ASPTM) Messages (See Section 3.7)


- (void)processASPAC:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received ASPAC"];

    /* ASP Active*/
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processASPAC"];
    }
    [_as aspActive:self reason:@"ASPAC received"];
    self.m3ua_asp_status =  M3UA_STATUS_IS;
    [self sendASPAC_ACK:params];
}

- (void)processASPIA:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received ASPIA"];
    /* ASP Inactive */
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processASPIA"];
    }

    [_as aspInactive:self reason:@"ASPIA received"];
    self.m3ua_asp_status =  M3UA_STATUS_INACTIVE;
    [self sendASPIA_ACK:params];
}

- (void)processASPAC_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received ASPAC_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"processASPAC_ACK"];
        [self logDebug:@" status is now IS"];
        [self logDebug:@" stop reopen timer1"];
        [self logDebug:@" stop reopen timer2"];
        [self logDebug:@" start linktest timer"];
    }
    if(_m3ua_asp_status == M3UA_STATUS_INACTIVE)
    {
        /* link just came up, why are we getting ASP_AC? */
        [self stopReopenTimer1];
        [self stopReopenTimer2];
        [_linktest_timer stop];
        if(_linktest_timer_value > 0)
        {
            [_linktest_timer start];
        }
        self.m3ua_asp_status =  M3UA_STATUS_IS;
        [_as aspActive:self reason:@"ASPAC_ACK received"];
    }
    else if(_m3ua_asp_status == M3UA_STATUS_IS)
    {
        [_linktest_timer stop];
        if(_linktest_timer_value > 0)
        {
            [_linktest_timer start];
        }
        self.m3ua_asp_status =  M3UA_STATUS_IS;
        [_as aspActive:self reason:@"ASPAC_ACK received"];
    }
    else
    {
        [self logDebug:@"received ASPAC-ACK while in wrong state. Powering down to restart"];
        [self powerOff:@"received ASPAC-ACK while in wrong state"];
        [self startReopenTimer1];
    }
}

- (void)processASPIA_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received ASPIA_ACK"];

    /* ASP Inactive acknowledgment */
    self.m3ua_asp_status =  M3UA_STATUS_INACTIVE;
    [_as aspInactive:self reason:@"ASPIC_ACK received"];
}

#pragma mark -
#pragma mark Routing Key Management Messages

- (void)processREG_REQ:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received REG_REQ(ignored)"];
    /* Registration Request */
}

- (void)processREG_RSP:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received REG_RSP(ignored)"];
    /* Registration Response */

}

- (void)processDEREG_REQ:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received DEREG_REQ(ignored)"];
    /* Deregistration Request */
}

- (void)processDEREG_RSP:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"received DEREG_RSP(ignored)"];
    /* Deregistration Response */
}

#pragma mark -
#pragma mark Sending messages


-(void)sendPdu:(NSData *)data
         label:(UMMTP3Label *)label
       heading:(int)heading
            ni:(int)ni
            mp:(int)mp
            si:(int)si
    ackRequest:(NSDictionary *)ackRequest
 correlationId:(NSNumber *)correlation_id
{
    [self sendPdu:data
              label:label
          heading:heading
                 ni:ni
                 mp:mp
                 si:si
       ackRequest:ackRequest
      correlationId:correlation_id
            options:NULL];
}

-(void)sendPdu:(NSData *)data
         label:(UMMTP3Label *)label
       heading:(int)heading
            ni:(int)ni
            mp:(int)mp
            si:(int)si
    ackRequest:(NSDictionary *)ackRequest
 correlationId:(NSNumber *)correlation_id
       options:(NSDictionary *)options
{  
    UMMTP3Label *translatedLabel = [_as localToRemoteLabel:label];
    ni = [_as localToRemoteNetworkIndicator:ni];

    uint8_t header[12];
    uint32_t opc = translatedLabel.opc.integerValue;
    uint32_t dpc = translatedLabel.dpc.integerValue;

    header[0] = (opc & 0xFF000000) >> 24;
    header[1] = (opc & 0x00FF0000) >> 16;
    header[2] = (opc & 0x0000FF00) >> 8;
    header[3] = (opc & 0x000000FF) >> 0;
    header[4] = (dpc & 0xFF000000) >> 24;
    header[5] = (dpc & 0x00FF0000) >> 16;
    header[6] = (dpc & 0x0000FF00) >> 8;
    header[7] = (dpc & 0x000000FF) >> 0;
    header[8] = si & 0xFF;
    header[9] = ni & 0xFF;
    header[10] = mp & 0xFF;
    header[11] = label.sls & 0xFF;
    NSMutableData *pdu = [NSMutableData dataWithBytes:header length:12];
    [pdu appendData:data];

    [_outboundThroughputPackets increaseBy:1];
    [_as.outboundThroughputPackets increaseBy:1];
    [_as.mtp3.outboundThroughputPackets increaseBy:1];
    [_outboundThroughputBytes increaseBy:(uint32_t)pdu.length];
    [_as.outboundThroughputBytes increaseBy:(uint32_t)pdu.length];
    [_as.mtp3.outboundThroughputBytes increaseBy:(uint32_t)pdu.length];

    UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
    if(_as.networkAppearance)
    {
        pl[@(M3UA_PARAM_NETWORK_APPEARANCE)] = _as.networkAppearance;
    }
    if(_as.routingContext)
    {
        pl[@(M3UA_PARAM_ROUTING_CONTEXT)] = _as.routingContext;
    }
    pl[@(M3UA_PARAM_PROTOCOL_DATA)] = pdu;
    if(correlation_id)
    {
    	pl[@(M3UA_PARAM_CORRELATION_ID)] = correlation_id;
    }
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self.logFeed debugText:[NSString stringWithFormat:@"sending PDU %@",pdu]];
    }

    if(options)
    {
        if(options[@"info-string"])
        {
            pl[@(M3UA_PARAM_INFO_STRING)] = options[@"info-string"];
        }
    }
    [self sendDATA:pl];
}

-(void)sendPduCT:(int)classType pdu:(NSData *)paramsPdu stream:(int)stream
{
    [self sendPduClass: ((classType >> 8) & 0xFF) type:(classType & 0xFF) pdu:paramsPdu stream:stream];
}

- (NSData *)paramsList:(UMSynchronizedSortedDictionary *)paramsList
{
    
    NSMutableData *d = [[NSMutableData alloc]init];
    if((paramsList==NULL) || (paramsList.count==0))
    {
        return NULL;
    }
    NSArray *keys = [paramsList sortedKeys];
    for(id key in keys)
    {
        int ikey = [key  intValue];
        id value = paramsList[key];
        NSData *data;

        if([value isKindOfClass:[NSData class]])
        {
            data = (NSData *)value;
        }
        else if([value isKindOfClass:[NSString class]])
        {
            data =  [value dataUsingEncoding:NSUTF8StringEncoding];
        }
        else if([value isKindOfClass:[NSNumber class]])
        {
            uint32_t t = htonl([value intValue]);
            data = [[NSData alloc]initWithBytes:&t length:4];
        }
        else
        {
            [self addToLayerHistoryLog:@"UNKNOWN_DATATYPE parameter of unknonw type to be encoded for M3UA parameters"];
            [self addToLayerHistoryLog:[value description]];
        }
        [d appendByte:((ikey >> 8) & 0xFF)];
        [d appendByte:((ikey >> 0) & 0xFF)];

        NSUInteger len = data.length + 4;
        [d appendByte:((len >> 8) & 0xFF)];
        [d appendByte:((len >> 0) & 0xFF)];
        [d appendData:data];
        switch(len % 4) /* padding to 4 byte boundary */
        {
            case 3:
                [d appendByte:0x00];
                break;
            case 2:
                [d appendByte:0x00];
                [d appendByte:0x00];
                break;
            case 1:
                [d appendByte:0x00];
                [d appendByte:0x00];
                [d appendByte:0x00];
                break;
            case 0:
                break;
        }
    }
    return d;
}

- (void)sendPduClass:(uint8_t) pclass
                type:(uint8_t)ptype
                 pdu:(NSData *)pdu
              stream:(int)streamId
{
    NSUInteger packlen = pdu.length + 8;
    NSMutableData *data = [[NSMutableData alloc]init];
    [data appendByte:0x01]; /* version 1 */
    [data appendByte:0x00];
    [data appendByte:pclass];
    [data appendByte:ptype];
    [data appendByte:((packlen & 0xFF000000) >> 24)];
    [data appendByte:((packlen & 0x00FF0000) >> 16)];
    [data appendByte:((packlen & 0x0000FF00) >> 8)];
    [data appendByte:((packlen & 0x000000FF) >> 0)];
    if(pdu.length > 0)
    {
        [data appendData:pdu];
    }
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"SEND_PDU:"];
        [self logDebug:[[NSString alloc]initWithFormat:@" class: %d",(int)pclass]];
        [self logDebug:[[NSString alloc]initWithFormat:@" type: %d",(int)ptype]];
        [self logDebug:[[NSString alloc]initWithFormat:@" pdu: %@",[pdu hexString]]];
        [self logDebug:[[NSString alloc]initWithFormat:@" stream: %d",streamId ]];
    }
    if(_tcpSocket)
    {
        [_tcpSocket sendData:data];
    }
    else
    {
        if(_sctpLink==NULL)
        {
            [self logMajorError:@"trying to send packet on _sctpLink==NULL"];
        }
        [_sctpLink dataFor:self
                      data:data
                  streamId:streamId
                protocolId:SCTP_PROTOCOL_IDENTIFIER_M3UA
                ackRequest:NULL];
    }
}

-(void)sendASPUP:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPUP"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPUP"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPUP pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspupTxCount increaseBy:1];
}

-(void)sendASPUP_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPUP_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPUP_ACK"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPUP_ACK pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspupackTxCount increaseBy:1];

}

-(void)sendASPIA:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPIA"];

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPIA"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPIA pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspiaTxCount increaseBy:1];

}

-(void)sendASPAC:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPAC"];

    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPAC"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPAC pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspacTxCount increaseBy:1];

}

-(void)sendASPAC_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPAC_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPAC_ACK"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPAC_ACK pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspacackTxCount increaseBy:1];

}

-(void)sendASPIA_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPIA_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPIA_ACK"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPIA_ACK pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspiaackTxCount increaseBy:1];

}

-(void)sendASPDN:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPDN"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPDN"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPDN pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspdnTxCount increaseBy:1];

}

-(void)sendASPDN_ACK:(UMSynchronizedSortedDictionary *)params
{
    [_layerHistory addLogEntry:@"sending ASPDN_ACK"];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendASPDN_ACK"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_ASPDN_ACK pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uaaspdnackTxCount increaseBy:1];

}


-(void)sendDAUD:(UMSynchronizedSortedDictionary *)params
{
    if(_as.mode != UMM3UAApplicationServerMode_client)
    {
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"sendDAUD"];
        }
        NSData *paramsPdu = [self paramsList:params];
        [self sendPduCT:M3UA_CLASS_TYPE_DAUD pdu:paramsPdu stream:0];
        [_as.prometheusMetrics.m3uadaudTxCount increaseBy:1];
    }
}


-(void)sendDAVA:(UMSynchronizedSortedDictionary *)params
{
    if(_as.mode != UMM3UAApplicationServerMode_client)
    {
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"sendDAVA"];
        }
        NSData *paramsPdu = [self paramsList:params];
        [self sendPduCT:M3UA_CLASS_TYPE_DAVA pdu:paramsPdu stream:0];
        [_as.prometheusMetrics.m3uadavaTxCount increaseBy:1];
    }
}

-(void)sendDUNA:(UMSynchronizedSortedDictionary *)params
{
    if(_as.mode != UMM3UAApplicationServerMode_client)
    {
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"sendDUNA"];
        }
        NSData *paramsPdu = [self paramsList:params];
        [self sendPduCT:M3UA_CLASS_TYPE_DUNA pdu:paramsPdu stream:0];
        [_as.prometheusMetrics.m3uadunaTxCount increaseBy:1];
    }
}

-(void)sendDRST:(UMSynchronizedSortedDictionary *)params
{
    if(_as.mode != UMM3UAApplicationServerMode_client)
    {
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"sendDRST"];
        }
        NSData *paramsPdu = [self paramsList:params];
        [self sendPduCT:M3UA_CLASS_TYPE_DRST pdu:paramsPdu stream:0];
        [_as.prometheusMetrics.m3uadavaTxCount increaseBy:1];
    }
}


-(void)sendDATA:(UMSynchronizedSortedDictionary *)params
{
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendDATA"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_DATA pdu:paramsPdu stream:1];
    [_as.prometheusMetrics.m3uadataTxCount increaseBy:1];
    [_as.prometheusMetrics.msuTxThroughput increaseBy:1];
    [_as.prometheusMetrics.msuTxCount increaseBy:1];
}

-(void)sendBEAT:(UMSynchronizedSortedDictionary *)params
{
    self.lastBeatSent = [NSDate date];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendBEAT"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_BEAT pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uabeatTxCount increaseBy:1];

}

-(void)sendBEAT_ACK:(UMSynchronizedSortedDictionary *)params
{
    self.lastBeatAckSent = [NSDate date];
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logDebug:@"sendBEAT_ACK"];
    }
    NSData *paramsPdu = [self paramsList:params];
    [self sendPduCT:M3UA_CLASS_TYPE_BEAT_ACK pdu:paramsPdu stream:0];
    [_as.prometheusMetrics.m3uabeatackTxCount increaseBy:1];
}


/////////////////////////////



#pragma mark -
#pragma mark SCTP callbacks

-(UMM3UA_Status)m3ua_asp_status
{
    return _m3ua_asp_status;
}

-(void)setM3ua_asp_status:(UMM3UA_Status)status
{
    UMM3UA_Status oldStatus = _m3ua_asp_status;
    _m3ua_asp_status = status;
    if(oldStatus != status)
    {
        NSString *s = [NSString stringWithFormat:@"%@ -> %@",[UMM3UAApplicationServer statusString:oldStatus],
         [UMM3UAApplicationServer statusString:status] ];
        [_layerHistory addLogEntry:s];
    }
    [_as updateLinkSetStatus];
}


- (NSString *)name
{
    return self.layerName;
}

- (void)setName:(NSString *)name
{
    self.layerName = name;
}

- (void) sctpStatusIndication:(UMLayer *)caller
                       userId:(id)uid
                       status:(UMSocketStatus)new_status
                       reason:(NSString *)reason
                       socket:(NSNumber *)socketNumber
{    
    UMSocketStatus	old_status;
    old_status = _sctp_status;
    if(self.logLevel <= UMLOG_DEBUG)
    {
        NSString *s = [NSString stringWithFormat:@"sctpStatusIndication: %s->%s Reason %@",
                       get_sctp_status_string(old_status),
                       get_sctp_status_string(new_status),
                       (reason ? reason : @"undefined")];
        [self logDebug:s];
    }
    if(old_status == new_status)
    {
        return;
    }
    _sctp_status = new_status;
    switch(_sctp_status)
    {
        case UMSOCKET_STATUS_FOOS:
        case UMSOCKET_STATUS_OFF:
            [self sctpReportsDown];
            break;
        case UMSOCKET_STATUS_OOS:
            break;
        case UMSOCKET_STATUS_IS:
            [self sctpReportsUp];
            break;
        case UMSOCKET_STATUS_LISTENING:
            break;
    }
}

- (void) tcpStatusIndication:(UMSocketStatus)new_status reason:(NSString *)reason
{
    UMSocketStatus    old_status;
    old_status = _tcp_status;
    if(self.logLevel <= UMLOG_DEBUG)
    {
        
        NSString *s = [NSString stringWithFormat:@"tcpStatusIndication: %s->%s Reason %@",
                       get_tcp_status_string(old_status),
                       get_tcp_status_string(new_status),
                       (reason ? reason : @"undefined")];
        [self logDebug:s];
    }
    if(old_status == new_status)
    {
        return;
    }
    _tcp_status = new_status;
    if(old_status !=new_status)
    {
        switch(_tcp_status)
        {
            case UMSOCKET_STATUS_FOOS:
            case UMSOCKET_STATUS_OFF:
                [self tcpReportsDown];
                break;
            case UMSOCKET_STATUS_OOS:
                break;
            case UMSOCKET_STATUS_IS:
                [self tcpReportsUp];
                break;
            case UMSOCKET_STATUS_LISTENING:
                break;
        }
    }
}


/* start is called if the SCTP link is confirmed to be up */
- (void)start
{
    [_layerHistory addLogEntry:@"start"];
    _aspup_received = 0;
    self.m3ua_asp_status = M3UA_STATUS_BUSY;

    /* INFO String: variable length¬
     2190 ¬
     2191 The optional INFO String parameter can carry any meaningful UTF-8¬
     2192 [10] character string along with the message. Length of the INFO¬
     2193 String parameter is from 0 to 255 octets. No procedures are¬
     2194 presently identified for its use, but the INFO String MAY be used¬
     2195 for debugging purposes. An INFO String with a zero-length¬
     2196 parameter is not considered an error (a zero length parameter is¬
     2197 one in which the Length field in the TLV will be set to 4).¬
    */
    if(_as.send_aspup) /* we send ASPUP when we are client or peer but not when we are server */
    {
        UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init]; /* info like in DUNA */
        if(_infoText)
        {
            pl[@(M3UA_PARAM_INFO_STRING)] = _infoText;
        }
        else
        {
            pl[@(M3UA_PARAM_INFO_STRING)] = [NSString stringWithFormat: @"ulibmtp3 %s",ULIBMTP3_VERSION];
        }

        /*
         ASP Identifier: 32-bit unsigned integer¬
         The optional ASP Identifier parameter contains a unique value that¬
         is locally significant among the ASPs that support an AS.  The SGP¬
         should save the ASP Identifier to be used, if necessary, with the¬
         Notify message (see Section 3.8.2).¬
         The format and description of the optional INFO String parameter¬
         are the same as for the DUNA message (see Section 3.4.1).
        */
        if(_aspIdentifier)
        {
            pl[@(M3UA_PARAM_ASP_IDENTIFIER)] = _aspIdentifier;
        }
        [self sendASPUP:pl];
    }

    if(_beatTime >= 1.0)
    {
        if(_beatTimer==NULL)
        {
            _beatTimer = [[UMTimer alloc]initWithTarget:self
                                               selector:@selector(beatTimerEvent:)
                                                 object:NULL
                                                seconds:_beatTime
                                                   name:@"m3ua_asp_beatTimer"
                                                repeats:YES
                                        runInForeground:YES];
        }
        else
        {
            _beatTimer.seconds = _beatTime;
        }
        [self stopBeatTimer];
        [self startBeatTimer];
    }
    else
    {
        [self stopBeatTimer];
    }
}

- (void)stop
{
    [_layerHistory addLogEntry:@"stop"];
    [self stopBeatTimer];
    if(self.m3ua_asp_status==M3UA_STATUS_IS)
    {
        [self sendASPIA:NULL];
        self.m3ua_asp_status=M3UA_STATUS_INACTIVE;
    }
    if(self.m3ua_asp_status==M3UA_STATUS_INACTIVE)
    {
        [self sendASPDN:NULL];
        self.m3ua_asp_status = M3UA_STATUS_BUSY;
    }
}

- (void)forcedPowerOn
{
    _forcedOutOfService = NO;
    [self powerOn:@"forced-power-on"];
}

- (void)forcedPowerOff
{
    _forcedOutOfService = YES;
    [self powerOff:@"forced-power-off"];
}

- (void)powerOn
{
    [self powerOn:NULL];
}

- (void)powerOn:(NSString *)reason
{
    [_layerHistory addLogEntry:[NSString stringWithFormat:@"powerOn requessted. %@",(reason ? reason : @"")]];

    if(_forcedOutOfService==YES)
    {
        [self logInfo:@"powerOn ignored due to forcedOutOfService"];
        [_layerHistory addLogEntry:@"powerOn ignored due to forcedOutOfService"];
        return;
    }
    ummutex_lock(_aspLock);
    if(self.logLevel <= UMLOG_DEBUG)
    {
        [self logInfo:@"powerOn"];
        [_layerHistory addLogEntry:[NSString stringWithFormat:@"powerOn %@",(reason ? reason : @"")]];
    }
    self.m3ua_asp_status = M3UA_STATUS_OOS;
    [_speedometer clear];
    [_submission_speed clear];
    _speed_within_limit = YES;
    [self stopReopenTimer1];
    if(_m3uaMode == M3UAMode_TCP_Client)
    {
        UMM3UATcpRegistry *registry = _as.mtp3.m3ua_tcp_registry;
        [registry addConnection:self remoteAddress:_tcpRemoteAddress remotePort:_tcpRemotePort];
        _tcpSocket = [[UMSocket alloc]initWithType:UMSOCKET_TYPE_TCP name:[NSString stringWithFormat:@"tcp(%@)",_layerName]];
        _tcpSocket.requestedLocalAddress    = _tcpLocalAddress;
        _tcpSocket.localHost                = [[UMHost alloc]initWithAddress:_tcpLocalAddress];
        _tcpSocket.remoteHost               = [[UMHost alloc]initWithAddress:_tcpRemoteAddress];
        _tcpSocket.requestedLocalPort       = _tcpLocalPort;
        _tcpSocket.requestedRemotePort      = _tcpRemotePort;
        UMSocketError err = [_tcpSocket connect];
        if(err == UMSocketError_no_error)
        {
            _tcpReceiver = [[UMM3UATcpReceiver alloc]initWithSocket:_tcpSocket registry:registry asp:self logFeed:_logFeed logLevel:_logLevel];
            [_tcpReceiver startBackgroundTask];
            [self tcpReportsUp];
        }
        else
        {
            NSLog(@"error: %@",[UMSocket getSocketErrorString:err]);
        }
    }
    else if(_m3uaMode == M3UAMode_TCP_Server)
    {
        UMM3UATcpRegistry *registry = _as.mtp3.m3ua_tcp_registry;
        if(_listener == NULL)
        {
            _listener = [registry getOrCreateListener:_tcpLocalAddress port:_tcpLocalPort logFeed:_logFeed logLevel:_logLevel];
        }
        [_listener startListener];
        [registry addConnection:self remoteAddress:_tcpRemoteAddress remotePort:_tcpRemotePort];
        _tcpSocket = NULL;
    }
    else
    {
        [_sctpLink openFor:self sendAbortFirst:NO reason:(reason ? reason : @"m3ua-poweron")];
    }
    [self startReopenTimer2];
    ummutex_unlock(_aspLock);
}

- (void)powerOff
{
    [self powerOff:NULL];
}

- (void)powerOff:(NSString *)reason
{
    _aspup_received = 0;
    ummutex_lock(_aspLock);
    @try
    {
        [self stopBeatTimer];
        if(self.logLevel <= UMLOG_DEBUG)
        {
            [self logDebug:@"powerOff"];
        }
        switch(self.m3ua_asp_status)
        {
            case M3UA_STATUS_IS:    /* in service */
                [self sendASPIA:NULL];
                self.m3ua_asp_status=M3UA_STATUS_INACTIVE; /* we dont await ASPIA_ACK */
                FALLTHROUGH;

            case M3UA_STATUS_INACTIVE:  /* sctp is up, ASPUP received but not in active state */
                [self sendASPDN:NULL];
                self.m3ua_asp_status = M3UA_STATUS_BUSY;
                FALLTHROUGH;

            case M3UA_STATUS_BUSY: /* sctp is up but ASPUP is not received */
            case M3UA_STATUS_OOS:       /* sctp is down, but connection is requested */
                [_sctpLink closeFor:self reason:reason];
                self.m3ua_asp_status = M3UA_STATUS_OFF;
                FALLTHROUGH;

            case M3UA_STATUS_OFF:
            case M3UA_STATUS_UNUSED:
                [_speedometer clear];
                [_submission_speed clear];
                _speed_within_limit = YES;
                self.m3ua_asp_status = M3UA_STATUS_OFF;
                break;
        }
        ummutex_unlock(_aspLock);
        usleep(500000);
        ummutex_lock(_aspLock);
        if(_forcedOutOfService == NO)
        {
            if(_sctpLink.isPassive)
            {
                /* we have to restart the listener if its not running */
                [_sctpLink openFor:self sendAbortFirst:NO reason:@"passive-reopen"];
            }
            else
            {
                /* if we are connecting outbound, we let the reopen timer restart the connection*/
                [_layerHistory addLogEntry:@" we let the reopen timer restart the outbound connection"];
                [self startReopenTimer1];
            }
        }
    }
    @finally
    {
        ummutex_unlock(_aspLock);
    }
}

- (void)lookForIncomingPdu:(int)streamId
{
    const unsigned char *data = NULL;
    uint32_t    len = 0;
    uint8_t     pversion;
    uint8_t     pclass;
    uint8_t     ptype;
    uint32_t    packlen;

    NSMutableData *incomingStream;
    if(streamId == 0)
    {
        incomingStream = _incomingStream0;
    }
    else
    {
        incomingStream = _incomingStream1;
    }

    len = (uint32_t)incomingStream.length;
    while(len >= 8)
    {
        data = incomingStream.bytes;

        pversion = data[0];
        pclass    =  data[2];
        ptype    =  data[3];
        packlen =  ntohl(*(uint32_t *)&data[4]);
        if(len<packlen)
        {
            if(self.logLevel <= UMLOG_WARNING)
            {
                [self logWarning:@"M3UA-ASP: M3UA packet header requires more data than present"];
            }
            break;
        }

        if(packlen <= len)
        {
            if(self.logLevel <= UMLOG_DEBUG)
            {
                [self logDebug:@"M3UA Packet:"];
                [self logDebug:[NSString stringWithFormat:@" Version: %d",(int)pversion]];
                [self logDebug:[NSString stringWithFormat:@" Class: %d (%s)", (int)pclass,m3ua_class_string(pclass)]];
                [self logDebug:[NSString stringWithFormat:@" Type: %d (%s)",  (int)ptype, m3ua_type_string(pclass,ptype)]];
            }
            const uint8_t *d = (const uint8_t *)incomingStream.bytes;
            NSData *pdu = [NSData dataWithBytes:&d[8] length:packlen-8];
            [self processPdu:pversion class:pclass type:ptype pdu:pdu];
            [incomingStream replaceBytesInRange:NSMakeRange(0,packlen)
                                      withBytes:NULL
                                         length:0];
            //len = len - packlen;
        }
        len = (uint32_t)incomingStream.length;
    }
}


- (void) processPdu:(int)version
              class:(int)pclass
               type:(int)ptype
                pdu:(NSData *)pdu
{
    @autoreleasepool
    {
        int		pos = 0;
        uint16_t	param_len;	/* effective */
        uint16_t	param_len2;	/* padded, rounded to the next 4 byte boundary */
        uint16_t	classtype;

        classtype = (pclass << 8) | ptype;


        pos=0;
        UMSynchronizedSortedDictionary	*params = [[UMSynchronizedSortedDictionary alloc]init];
        NSUInteger len = pdu.length;
        const uint8_t *bytes = pdu.bytes;

        while((pos+4)<len)
        {
            uint16_t param_type= ntohs(*(uint16_t *)&bytes[pos]);
            param_len = (bytes[pos+2] << 8) | bytes[pos+3];
            /* param_len2 is the length of the data including padding */
            if((param_len % 4)==0)
            {
                param_len2 = param_len;
            }
            else
            {
                param_len2 = (param_len+3) & ~0x03;
            }
            if((pos + param_len2) > len)
            {
                break;
            }
            if((pos + param_len) > len)
            {
                break;
            }

            NSData *data = [NSData dataWithBytes:&bytes[pos+4] length:(param_len-4)];
            pos += param_len2;
            if(self.logLevel <= UMLOG_DEBUG)
            {
                [self logDebug:@"M3UA Packet:"];
                [self logDebug:[NSString stringWithFormat:@"  Parameter: 0x%04x (%s)",param_type,m3ua_param_name(param_type)]];
                [self logDebug:[NSString stringWithFormat:@"  Data: %@",[data hexString]]];
            }
            params[@(param_type)]=data;
        }

        switch(classtype)
        {
            case M3UA_CLASS_TYPE_BEAT:
                [self processBEAT:params];
                [_as.prometheusMetrics.m3uabeatRxCount increaseBy:1];
                return;
            case M3UA_CLASS_TYPE_BEAT_ACK:
                [self processBEAT_ACK:params];
                [_as.prometheusMetrics.m3uabeatackRxCount increaseBy:1];
                return;
            case M3UA_CLASS_TYPE_ERR: /* management */
                [self processERR:params];
                [_as.prometheusMetrics.m3uaerrRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_NTFY:
                [self processNTFY:params];
                [_as.prometheusMetrics.m3uantfyRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DATA:
                [_as.speedometerRx increase];
                [_as.speedometerRxBytes increaseBy:(uint32_t)pdu.length];
                [self processDATA:params];
                [_as.prometheusMetrics.m3uadataRxCount increaseBy:1];
                [_as.prometheusMetrics.msuRxThroughput increaseBy:1];
                [_as.prometheusMetrics.msuRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DUNA:
                [self processDUNA:params];
                [_as.prometheusMetrics.m3uadunaRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DAVA:
                [self processDAVA:params];
                [_as.prometheusMetrics.m3uadavaRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DAUD:
                [self processDAUD:params];
                [_as.prometheusMetrics.m3uadaudRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_SCON:
                [self processSCON:params];
                [_as.prometheusMetrics.m3uasconRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DUPU:
                [self processDUPU:params];
                [_as.prometheusMetrics.m3uadupuRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DRST:
                [self processDRST:params];
                [_as.prometheusMetrics.m3uadrstRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPUP:
                [self processASPUP:params];
                [_as.prometheusMetrics.m3uaaspupRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPDN:
                [self processASPDN:params];
                [_as.prometheusMetrics.m3uaaspdnRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPUP_ACK:
                [self processASPUP_ACK:params];
                [_as.prometheusMetrics.m3uaaspupackRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPDN_ACK:
                [self processASPDN_ACK:params];
                [_as.prometheusMetrics.m3uaaspdnackRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPAC:
                [self processASPAC:params];
                [_as.prometheusMetrics.m3uaaspacRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPIA:
                [self processASPIA:params];
                [_as.prometheusMetrics.m3uaaspiaRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPAC_ACK:
                [self processASPAC_ACK:params];
                [_as.prometheusMetrics.m3uaaspacackRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_ASPIA_ACK:
                [self processASPIA_ACK:params];
                [_as.prometheusMetrics.m3uaaspiaackRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_REG_REQ:
                [self processREG_REQ:params];
                [_as.prometheusMetrics.m3uaregreqRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_REG_RSP:
                [self processREG_RSP:params];
                [_as.prometheusMetrics.m3uaregrspRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DEREG_REQ:
                [self processDEREG_REQ:params];
                [_as.prometheusMetrics.m3uaderegreqRxCount increaseBy:1];
                break;
            case M3UA_CLASS_TYPE_DEREG_RSP:
                [self processDEREG_RSP:params];
                [_as.prometheusMetrics.m3uaderegrspRxCount increaseBy:1];
                break;
        }
    }
}

-(void) protocolViolation: (NSString *)reason
{
    @autoreleasepool
    {
        NSString *e = [NSString stringWithFormat:@"PROTOCOL VIOLATION: %@",reason];
        [self logMajorError:e];
        [self powerOff:@"protocol-violation"];
    }
}


- (void) sctpDataIndication:(UMLayer *)caller
                     userId:(id)uid
                   streamId:(uint16_t)streamID
                 protocolId:(uint32_t)pid
                       data:(NSData *)data
{
    [self sctpDataIndication:caller
                         userId:uid
                       streamId:streamID
                     protocolId:pid
                           data:data
                      socket:NULL];
}

- (void) sctpDataIndication:(UMLayer *)caller
                     userId:(id)uid
                   streamId:(uint16_t)streamID
                 protocolId:(uint32_t)pid
                       data:(NSData *)data
                     socket:(NSNumber *)socket
{
    @autoreleasepool
    {
        /*RC 4666 says pid should be 3 (M3UA) but 0 (unspecified) is
         also allowd (but makes debugging more difficult */
        if((pid != SCTP_PROTOCOL_IDENTIFIER_M3UA) && (pid != 0))
        {
            NSMutableString *s = [[NSMutableString alloc]init];
            [s appendString:@"----PROTOCOL IDENTIFIER IS NOT M3UA----"];
            [s appendString:@"\n  in sctpDataIndication:"];
            [s appendFormat:@"\n    data: %@",data.description];
            [s appendFormat:@"\n    streamId: %d",streamID];
            [s appendFormat:@"\n    protocolId: %d",pid];
            [s appendFormat:@"\n    userId: %@",caller  ? caller: @"(null)"];
            [self protocolViolation:s];
            return;
        }
        ummutex_lock(_incomingStreamLock);
        @try 
        {
            if(self.logLevel <= UMLOG_DEBUG)
            {
                [self logDebug:@"sctpDataIndication"];
                [self logDebug:[NSString stringWithFormat:@" rx-streamid: %d",streamID]];
                [self logDebug:[NSString stringWithFormat:@" rx-data: %@",[data hexString]]];
            }
            if(streamID == 0)
            {
                if(_incomingStream0 == NULL)
                {
                    _incomingStream0 = [[NSMutableData alloc]init];
                }
                [_incomingStream0 appendData:data];
                [self lookForIncomingPdu:streamID];
            }
            else
            {
                if(_incomingStream1 == NULL)
                {
                    _incomingStream1 = [[NSMutableData alloc]init];
                }
                [_incomingStream1 appendData:data];
                [self lookForIncomingPdu:streamID];
            }
        }
        @finally
        {
            ummutex_unlock(_incomingStreamLock);
        }

    }
}

- (void) tcpDataIndication:(NSData *)data
{
    @autoreleasepool
    {
        ummutex_lock(_incomingStreamLock);
        @try
        {
            if(self.logLevel <= UMLOG_DEBUG)
            {
                [self logDebug:@"tcpDataIndication"];
                [self logDebug:[NSString stringWithFormat:@" rx-data: %@",[data hexString]]];
            }
            if(_incomingStream0 == NULL)
            {
                _incomingStream0 = [[NSMutableData alloc]init];
            }
            [_incomingStream0 appendData:data];
            [self lookForIncomingPdu:0];
        }
        @finally
        {
            ummutex_unlock(_incomingStreamLock);
        }
    }
}


- (void) sctpMonitorIndication:(UMLayer *)caller
                        userId:(id)uid
                      streamId:(uint16_t)sid
                    protocolId:(uint32_t)pid
                          data:(NSData *)d
                      incoming:(BOOL)in
                        socket:(NSNumber *)socket
{

}


- (void) adminAttachConfirm:(UMLayer *)attachedLayer
                     userId:(id)uid
{

}


- (void) adminAttachFail:(UMLayer *)attachedLayer
                  userId:(id)uid
                  reason:(NSString *)reason
{

}


- (void) adminDetachConfirm:(UMLayer *)attachedLayer
                     userId:(id)uid
{

}


- (void) adminDetachFail:(UMLayer *)attachedLayer
                  userId:(id)uid
                  reason:(NSString *)reason
{

}


- (void)sentAckConfirmFrom:(UMLayer *)sender
                  userInfo:(NSDictionary *)userInfo
{

}


- (void)sentAckFailureFrom:(UMLayer *)sender
                  userInfo:(NSDictionary *)userInfo
                     error:(NSString *)err
                    reason:(NSString *)reason
                 errorInfo:(NSDictionary *)ei
{

}



- (NSDictionary *)config
{
    return [_config copy];
}


- (void)setConfig:(NSDictionary *)cfg applicationContext:(id<UMLayerMTP3ApplicationContextProtocol>)appContext
{
    _config = [cfg copy];
    @autoreleasepool
    {
#ifdef M3UA_TCP_DEBUG
        NSLog(@"Config:%@",cfg);
#endif
        [UMUtil randomFrom:M3UA_DEFAULT_REOPEN1_TIMER to:M3UA_DEFAULT_REOPEN1_TIMER+3];
        _reopen_timer1_value  = [UMUtil randomFrom:M3UA_DEFAULT_REOPEN1_TIMER to:M3UA_DEFAULT_REOPEN1_TIMER+3];;
        _reopen_timer2_value  = [UMUtil randomFrom:M3UA_DEFAULT_REOPEN2_TIMER to:M3UA_DEFAULT_REOPEN2_TIMER+3];
        _linktest_timer_value = [UMUtil randomFrom:M3UA_DEFAULT_LINKTEST_TIMER to:M3UA_DEFAULT_LINKTEST_TIMER+3];
        _speed = M3UA_DEFAULT_SPEED;

        self.logLevel = UMLOG_MAJOR;
        
        if(cfg[@"beat-timer"])
        {
            _beatTime = [cfg[@"beat-timer"] doubleValue];
        }
        else
        {
            _beatTime = M3UA_DEFAULT_BEAT_TIMER;
        }
        if(cfg[@"beat-max-outstanding"])
        {
            _beatMaxOutstanding = [cfg[@"beat-max-outstanding"] intValue];
        }
        else
        {
            _beatMaxOutstanding = M3UA_DEFAULT_MAX_BEAT_OUTSTANDING;
        }

        if(cfg[@"name"])
        {
            self.layerName =  [cfg[@"name"] stringValue];
        }
        if(cfg[@"log-level"])
        {
            self.logLevel = [cfg[@"log-level"] intValue];
        }

        if(self.logLevel <=UMLOG_DEBUG)
        {
            [self logDebug:[NSString stringWithFormat:@"M3UA-ASP: setConfig: \n%@",cfg]];
        }

        if(cfg[@"tcp-remote-address"])
        {
            _tcpRemoteAddress = [cfg[@"tcp-remote-address"] stringValue];
#ifdef M3UA_TCP_DEBUG
            NSLog(@"_tcpRemoteAddress=%@",_tcpRemoteAddress);
#endif
        }
        if(cfg[@"tcp-local-address"])
        {
            _tcpLocalAddress = [cfg[@"tcp-local-address"] stringValue];
#ifdef M3UA_TCP_DEBUG
            NSLog(@"_tcpLocalAddress=%@",_tcpLocalAddress);
#endif
        }
        if(cfg[@"tcp-remote-port"])
        {
            _tcpRemotePort = [cfg[@"tcp-remote-port"] intValue];
#ifdef M3UA_TCP_DEBUG
            NSLog(@"_tcpRemotePort=%d",_tcpRemotePort);
#endif
        }
        if(cfg[@"tcp-local-port"])
        {
            _tcpLocalPort = [cfg[@"tcp-local-port"] intValue];
#ifdef M3UA_TCP_DEBUG
            NSLog(@"_tcpLocalPort=%d",_tcpLocalPort);
#endif
        }

        if(cfg[@"attach-to"])
        {
            NSString *attachTo =  [cfg[@"attach-to"] stringValue];
            _sctpLink = [appContext getSCTP:attachTo];
            if(_sctpLink==NULL)
            {
                [self logMajorError:[NSString stringWithFormat:@"M3UA-ASP: attaching to SCTP '%@' failed. layer not found",attachTo]];
            }
        }
        if (cfg[@"speed"])
        {
            _speed = [cfg[@"speed"] doubleValue];
        }
        if (cfg[@"reopen-timer1"])
        {
            _reopen_timer1_value = [cfg[@"reopen-timer1"] doubleValue];
        }
        if (cfg[@"reopen-timer2"])
        {
            _reopen_timer2_value = [cfg[@"reopen-timer2"] doubleValue];
        }
        if (cfg[@"linktest-timer"])
        {
            _linktest_timer_value = [cfg[@"linktest-timer"] doubleValue];
        }
        else
        {
            _linktest_timer_value = 30.0;
        }
        
        _reopen_timer1 = [[UMTimer alloc]initWithTarget:self
                                               selector:@selector(reopenTimer1Event:)
                                                 object:NULL
                                                seconds:_reopen_timer1_value
                                                   name:@"m3ua_asp_reopenTimer1"
                                                repeats:NO
                                        runInForeground:YES];
        
        _reopen_timer2 = [[UMTimer alloc]initWithTarget:self
                                               selector:@selector(reopenTimer2Event:)
                                                 object:NULL
                                                seconds:_reopen_timer2_value
                                                   name:@"m3ua_asp_reopenTimer2"
                                                repeats:NO
                                        runInForeground:YES];

        if(_linktest_timer_value>10.00)
        {
            if(_linktest_timer==NULL)
            {
                _linktest_timer = [[UMTimer alloc]initWithTarget:self
                                                        selector:@selector(linktestTimerEvent:)
                                                          object:NULL
                                                         seconds:_linktest_timer_value
                                                            name:@"m3ua_asp_linktestTimer"
                                                         repeats:NO
                                                 runInForeground:YES];
            }
            else
            {
                _linktest_timer.seconds = _linktest_timer_value;
            }
        }


        if(_beatTime >= 1.0)
        {
            if(_beatTimer==NULL)
            {
                _beatTimer = [[UMTimer alloc]initWithTarget:self
                                                   selector:@selector(beatTimerEvent:)
                                                     object:NULL
                                                    seconds:_beatTime
                                                       name:@"m3ua_asp_beatTimer"
                                                    repeats:YES
                                            runInForeground:YES];
            }
            else
            {
                _beatTimer.seconds = _beatTime;
            }
        }
        if(cfg[@"m3ua-as"])
        {
            NSString *as_name =  [cfg[@"m3ua-as"] stringValue];
            _as = [appContext getM3UAAS:as_name];
            if(_as==NULL)
            {
                [self logMajorError:[NSString stringWithFormat:@"M3UA-ASP: attaching to M3UA-AS '%@' failed. layer not found",as_name]];
            }
            [_as addAsp:self];
        }
        if((_as.mode == UMM3UAApplicationServerMode_client)
            && (_sctpLink==NULL)
            && (_tcpLocalAddress.length > 0)
         // && (_tcpLocalPort > 0)
            && (_tcpRemoteAddress.length > 0)
            && (_tcpRemotePort > 0))
        {
            _m3uaMode = M3UAMode_TCP_Client;
        }
        else if((_as.mode == UMM3UAApplicationServerMode_server)
            && (_sctpLink==NULL)
            && (_tcpLocalAddress.length > 0)
            && (_tcpLocalPort > 0)
            && (_tcpRemoteAddress.length > 0)
            //&& (_tcpRemotePort > 0)
                )
        {
            _m3uaMode = M3UAMode_TCP_Server;
        }
        else if((_as.mode == UMM3UAApplicationServerMode_server)
            && (_sctpLink)
            && (_tcpLocalAddress.length == 0)
            && (_tcpLocalPort == 0)
            && (_tcpRemoteAddress.length == 0)
            && (_tcpRemotePort == 0))
        {
            _m3uaMode = M3UAMode_SCTP_Server;
        }
        else if((_as.mode == UMM3UAApplicationServerMode_client)
            && (_sctpLink)
            && (_tcpLocalAddress.length == 0)
            && (_tcpLocalPort == 0)
            && (_tcpRemoteAddress.length == 0)
            && (_tcpRemotePort == 0))
        {
            _m3uaMode = M3UAMode_SCTP_Client;
        }
        else if((_as.mode == UMM3UAApplicationServerMode_peer)
            && (_sctpLink)
            && (_tcpLocalAddress.length == 0)
            && (_tcpLocalPort == 0)
            && (_tcpRemoteAddress.length == 0)
            && (_tcpRemotePort == 0))
        {
            _m3uaMode = M3UAMode_SCTP_Peer;
        }
        else
        {
            NSLog(@"_m3ua-asp: %@",_layerName);
            NSLog(@"_m3ua-as: %@",_as.layerName);
            NSLog(@"_sctpLink: %@",_sctpLink.layerName);
            NSLog(@"_tcpLocalAddress: %@",_tcpLocalAddress);
            NSLog(@"_tcpLocalPort: %d",_tcpLocalPort);
            NSLog(@"_tcpRemoteAddress: %@",_tcpRemoteAddress);
            NSLog(@"_tcpRemotePort: %d",_tcpRemotePort);
            NSLog(@"_config: %@",_config);
            
            UMAssert(0,@"Undefined M3UA-ASP configuration. Either attach-to and as mode client/server/peer must be set ot tcp-local-address,tcp-remote-address,tcp-local-port,tcp-remote-port and as mode client or server.");
        }
        if((_m3uaMode == M3UAMode_SCTP_Server) || (_m3uaMode == M3UAMode_SCTP_Client) || (_m3uaMode == M3UAMode_SCTP_Peer))
        {
            UMLayerSctpUserProfile *profile = [[UMLayerSctpUserProfile alloc]init];
            profile.statusUpdates = YES;
            [_sctpLink adminAttachFor:self
                              profile:profile
                               userId:self.layerName];
        }
        if((_m3uaMode == M3UAMode_TCP_Server) || (_m3uaMode == M3UAMode_TCP_Client))
        {
            UMM3UATcpRegistry *registry = _as.mtp3.m3ua_tcp_registry;
#ifdef M3UA_TCP_DEBUG
            NSLog(@"[registry addConnection:<%@> port:<%d> ..]",_tcpRemoteAddress,_tcpRemotePort);
#endif
            [registry addConnection:self remoteAddress:_tcpRemoteAddress remotePort:_tcpRemotePort];
            if(_m3uaMode == M3UAMode_TCP_Server)
            {
#ifdef M3UA_TCP_DEBUG
                NSLog(@"[registry getOrCreateListener:<%@> port:<%d> ..]",_tcpLocalAddress,_tcpLocalPort);
#endif
                _listener = [registry getOrCreateListener:_tcpLocalAddress port:_tcpLocalPort logFeed:_logFeed logLevel:_logLevel];
                [_listener startListener];
            }
        }
    }
}






- (void)sctpReportsUp
{
    @autoreleasepool
    {
        /***************************************************************************
         **
         ** called upon SCTP reporting a association to be up
         */
        
        [self logInfo:@"sctpReportsUp"];
        [_layerHistory addLogEntry:@"sctpReportsUp"];
        UMM3UA_Status oldStatus = self.m3ua_asp_status;
        self.m3ua_asp_status = M3UA_STATUS_BUSY;
        if(oldStatus == M3UA_STATUS_OFF)
        {
            [_lastLinkUps addEvent:@"sctpReportsUp"];
            [_as.mtp3 writeRouteStatusEventToLog:[NSString stringWithFormat:@"ASP %@ SCTP-UP",self.layerName]];
        }
        _aspup_received = 0;
        _unacknowledgedBeats = 0;
        [self start];
    }
}

- (void)sctpReportsDown
{
    @autoreleasepool
    {
        UMM3UA_Status oldStatus = self.m3ua_asp_status;
        if(oldStatus!= M3UA_STATUS_OFF)
        {
            self.m3ua_asp_status= M3UA_STATUS_OFF;
            [self logInfo:@"sctpReportsDown"];
            [_layerHistory addLogEntry:@"sctpReportsDown"];
            [_as.mtp3 writeRouteStatusEventToLog:[NSString stringWithFormat:@"ASP %@ SCTP-DOWN",self.layerName]];
            [_lastLinkDown addEvent:@"sctpReportsDown"];
            self.m3ua_asp_status = M3UA_STATUS_OFF;
            [self startReopenTimer1];
            [self stopReopenTimer2];
            [_as aspDown:self reason:@"sctpReportsDown"];
        }
    }
}

- (void)tcpReportsUp
{
    @autoreleasepool
    {
        /***************************************************************************
         **
         ** called upon TCP reporting a connection to be up
         */
        
        [self logInfo:@"tcpReportsUp"];
        [_layerHistory addLogEntry:@"tcpReportsUp"];
        UMM3UA_Status oldStatus = self.m3ua_asp_status;
        self.m3ua_asp_status = M3UA_STATUS_BUSY;
        if(oldStatus == M3UA_STATUS_OFF)
        {
            [_lastLinkUps addEvent:@"tcpReportsUp"];
            [_as.mtp3 writeRouteStatusEventToLog:[NSString stringWithFormat:@"ASP %@ TCP-UP",self.layerName]];
        }
        _aspup_received = 0;
        _unacknowledgedBeats = 0;
        [self start];
    }
}

- (void)tcpReportsDown
{
    @autoreleasepool
    {
        UMM3UA_Status oldStatus = self.m3ua_asp_status;
        if(oldStatus!= M3UA_STATUS_OFF)
        {
            self.m3ua_asp_status= M3UA_STATUS_OFF;
            [self logInfo:@"tcpReportsDown"];
            [_layerHistory addLogEntry:@"tcpReportsDown"];
            [_as.mtp3 writeRouteStatusEventToLog:[NSString stringWithFormat:@"ASP %@ TCP-DOWN",self.layerName]];
            [_lastLinkDown addEvent:@"sctpReportsDown"];
            self.m3ua_asp_status = M3UA_STATUS_OFF;
            [self startReopenTimer1];
            [self stopReopenTimer2];
            [_as aspDown:self reason:@"tcpReportsDown"];
        }
    }
}

- (NSData *)affectedPointcode:(UMMTP3PointCode *)pc mask:(int)mask
{
    uint8_t bytes[4];

    bytes[0] = mask & 0xFF;
    bytes[1] = (pc.pc >> 16) & 0xFF;
    bytes[2] = (pc.pc >> 8) & 0xFF;
    bytes[3] = (pc.pc >> 0) & 0xFF;
    return [NSData dataWithBytes:&bytes length:4];
}

- (void)advertizePointcodeAvailable:(UMMTP3PointCode *)pc mask:(int)mask
{
    NSString *reason = @"DAVA";
    
    UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
    UMMTP3PointCode *translatedPointCode = [_as localToRemotePointcode:pc];
    if(translatedPointCode.pc != pc.pc)
    {
        reason = [NSString stringWithFormat:@"DAVA(%d)",translatedPointCode.pc];
    }
    [_as.mtp3.routingUpdateDb logInboundLinkset:@""
                             outboundLinkset:_as.name
                                         dpc:pc
                                      status:@"available"
                                      reason:reason];
    [self setParam:pl identifier:M3UA_PARAM_AFFECTED_POINT_CODE value:[self affectedPointcode:translatedPointCode mask:mask]];
    [self sendDAVA:pl];
}

- (void)advertizePointcodeRestricted:(UMMTP3PointCode *)pc mask:(int)mask
{
    NSString *reason = @"DRST";
    UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
    UMMTP3PointCode *translatedPointCode = [_as localToRemotePointcode:pc];
    if(translatedPointCode.pc != pc.pc)
    {
        reason = [NSString stringWithFormat:@"DRST(%d)",translatedPointCode.pc];
    }
    [_as.mtp3.routingUpdateDb logInboundLinkset:@""
                             outboundLinkset:_as.name
                                         dpc:pc
                                      status:@"restricted"
                                      reason:reason];

    [self setParam:pl identifier:M3UA_PARAM_AFFECTED_POINT_CODE value:[self affectedPointcode:translatedPointCode mask:mask]];
    [self sendDRST:pl];
}

- (void)advertizePointcodeUnavailable:(UMMTP3PointCode *)pc mask:(int)mask
{
    NSString *reason = @"DUNA";
    UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
    UMMTP3PointCode *translatedPointCode = [_as localToRemotePointcode:pc];
    
    if(translatedPointCode.pc != pc.pc)
    {
        reason = [NSString stringWithFormat:@"DUNA(%d)",translatedPointCode.pc];
    }
    [_as.mtp3.routingUpdateDb logInboundLinkset:@""
                             outboundLinkset:_as.name
                                         dpc:pc
                                      status:@"unavailable"
                                      reason:reason];
    [self setParam:pl identifier:M3UA_PARAM_AFFECTED_POINT_CODE value:[self affectedPointcode:translatedPointCode mask:mask]];
    [self sendDUNA:pl];
}

- (void)goInactive
{
    if(self.active==YES)
    {
        if(_m3ua_asp_status == M3UA_STATUS_IS)
        {
            [self sendASPIA:NULL];
        }
    }
    self.m3ua_asp_status =  M3UA_STATUS_INACTIVE;
    [self.lastInactives addEvent:@"goInactive"];
}

- (void)goActive
{
    if(self.active==NO)
    {
        if(_m3ua_asp_status == M3UA_STATUS_INACTIVE)
        {
            [self sendASPAC:NULL];
        }
    }
    [self.lastActives addEvent:@"goActive-requested"];
}

- (NSString *)statusString
{
    switch(_m3ua_asp_status)
    {
        case    M3UA_STATUS_OFF:
            return @"OFF";

        case    M3UA_STATUS_OOS:
            return @"OOS";

        case    M3UA_STATUS_BUSY:
            return @"BUSY";

        case    M3UA_STATUS_INACTIVE:
            return @"INACTIVE";

        case    M3UA_STATUS_IS:
            return @"IS";

        default:
            return @"UNDEFINED";
    }
}

- (void)housekeeping
{
#if 0
    /* this is now done in the beat timer event */
    @autoreleasepool
    {
        if([_beatTimer isRunning])
        {
            if(_lastBeatSent)
            {
                NSTimeInterval diff = [[NSDate date]timeIntervalSinceDate:_lastBeatReceived];
                if(diff > (_beatMaxOutstanding * _beatTime))
                {
                    [self logMinorError:@"powering off due to missing beat-ack messages"];
                    [self powerOff:@"outstanding BEAT messages"];
                }
            }
        }
    }
#endif
}

- (UMSynchronizedSortedDictionary *)m3uaStatusDict
{
    UMSynchronizedSortedDictionary *dict = [[UMSynchronizedSortedDictionary alloc]init];
    dict[@"name"] = _layerName;
    dict[@"congested"] = _congested ? @"YES" : @"NO";
    dict[@"asp-status"] = [self statusString];
    dict[@"speed-limit-reached"] = _speedLimitReached ? @"YES" : @"NO";
    dict[@"speed-limit"] = @(_speedLimit);
    dict[@"aspup-received"] = _aspup_received ? @"YES" : @"NO";
    dict[@"standby-mode"] = _standby_mode ? @"YES" : @"NO";
    dict[@"linktest-timer-running"] = _linktest_timer.isRunning ? @"YES" : @"NO";
    dict[@"reopen-timer1-running"] = _reopen_timer1.isRunning ? @"YES" : @"NO";
    dict[@"reopen-timer2-running"] = _reopen_timer2.isRunning ? @"YES" : @"NO";
    switch(_as.mode)
    {
        case UMM3UAApplicationServerMode_server:
            dict[@"as.mode"] = @"server";
            break;

        case UMM3UAApplicationServerMode_client:
            dict[@"as.mode"] = @"client";
            break;

        case UMM3UAApplicationServerMode_peer:
            dict[@"as.mode"] = @"peer";
            break;
        default:
            dict[@"as.mode"] = @"undefined";
            break;
    }
    dict[@"as.send_aspup"] =  _as.send_aspup ? @"YES" : @"NO";
    dict[@"as.send_aspac"] =  _as.send_aspac ? @"YES" : @"NO";
    dict[@"as.await_aspup"] =  _as.await_aspup ? @"YES" : @"NO";
    dict[@"as.await_aspac"] =  _as.await_aspac ? @"YES" : @"NO";
    dict[@"configured-speed"] = @(_speed);
    dict[@"current-speed"] = [_speedometer getSpeedTripleJson];
    dict[@"submission-speed"] = [_submission_speed getSpeedTripleJson];
    dict[@"speed-within-limit"] = _speed_within_limit ? @"YES" : @"NO";
    dict[@"last-beat-received"] = _lastBeatReceived;
    dict[@"last-beat-ack-received"] = _lastBeatReceived;
    dict[@"last-beat-sent"] = _lastBeatSent;
    dict[@"last-beat-ack-sent"] = _lastBeatAckSent;
    dict[@"beat-timer-running"] = _beatTimer.isRunning ? @"YES" : @"NO";
    dict[@"housekeeping-timer-running"] = _houseKeepingTimer.isRunning ? @"YES" : @"NO";
    dict[@"inbound-bytes"] = [_inboundThroughputBytes getSpeedTripleJson];
    dict[@"inbound-packets"] = [_inboundThroughputPackets getSpeedTripleJson];
    dict[@"outbound-bytes"] = [_outboundThroughputBytes getSpeedTripleJson];
    dict[@"outbound-packets"] = [_outboundThroughputPackets getSpeedTripleJson];
    dict[@"last-events"] = [_layerHistory getLogArrayWithDatesAndOrder:YES];
    return dict;
}


- (void)startReopenTimer1
{
    if(_reopen_timer1_value > 0)
    {
        [_layerHistory addLogEntry:@"m3ua-asp-start-reopen-timer1"];
        if(_reopen_timer1==NULL)
        {
            _reopen_timer1 = [[UMTimer alloc]initWithTarget:self
                                                 selector:@selector(reopenTimer1Event:)
                                                   object:NULL
                                                  seconds:_reopen_timer1_value
                                                     name:@"reopen_timer1"
                                                  repeats:NO
                                          runInForeground:YES];
        }
        [_reopen_timer1 start];
    }
    else
    {
        [_layerHistory addLogEntry:@"start-reopen-timer1: timer value is 0"];
    }
}
- (void)stopReopenTimer1
{
    [_layerHistory addLogEntry:@"m3ua-asp-stop-reopen-timer1"];
    [_reopen_timer1 stop];
}

- (void)startReopenTimer2
{
    [_layerHistory addLogEntry:@"m3ua-asp-start-reopen-timer2"];
    if(_reopen_timer2_value > 0)
    {
        if(_reopen_timer2==NULL)
        {
            _reopen_timer2 = [[UMTimer alloc]initWithTarget:self
                                                 selector:@selector(reopenTimer2Event:)
                                                   object:NULL
                                                  seconds:_reopen_timer2_value
                                                     name:@"reopen_timer2"
                                                  repeats:NO
                                          runInForeground:YES];
        }
        [_reopen_timer2 start];
    }
    else
    {
        [_layerHistory addLogEntry:@"m3ua-start-reopen-timer2: timer value is 0"];
    }

}

- (void)stopReopenTimer2
{
    [_layerHistory addLogEntry:@"m3ua-stop-reopen-timer2"];
    [_reopen_timer2 stop];
}

- (void)reopenTimer1Event:(id)parameter
{
    [_layerHistory addLogEntry:@"m3ua-reopen-timer1-event"];
    [self powerOn:@"reopen-timer1 expired"];
}

- (void)reopenTimer2Event:(id)parameter
{
    @autoreleasepool
    {
        [_layerHistory addLogEntry:@"m3ua-reopenTimer2Event"];
        
        switch(self.m3ua_asp_status)
        {
            case M3UA_STATUS_IS:    /* in service */
                /* all is good */
                [_layerHistory addLogEntry:@"we are IN SERVICE. All is good"];
                [self stopReopenTimer2];
                break;
                
            case M3UA_STATUS_INACTIVE:  /* sctp is up, ASPUP received but not in active state */
                if(_standby_mode)
                {
                    /* thats where we want to be */
                }
                else
                {
                    [self sendASPDN:NULL];
                    [_layerHistory addLogEntry:@"m3ua-reopen-timer-event2 expired and not yet in service but inactive"];
                    [self powerOff:@"m3ua-reopen-timer-event2 expired and not yet in service but inactive"];
                    break;
                }
                break;
            default:
                [_layerHistory addLogEntry:@"m3ua-reopen-timer-event2 expired and not yet in service"];
                [self powerOff:@"m3ua-reopen-timer-event2 expired and not yet in service"];
                break;
        }
    }
}

- (void)linktestTimerEvent:(id)parameter
{
    ummutex_lock(_aspLock);
    @try
    {
        /* if status is out of service, we restart the link */
        switch(self.m3ua_asp_status)
        {
            case M3UA_STATUS_INACTIVE: /* sctp is up, ASPUP received but not in active state */
                if(self.logLevel <= UMLOG_DEBUG)
                {
                    [self logDebug:@"linktest_timer_fires we are in state M3UA_STATUS_INACTIVE"];
                }
                if(_as.send_aspac)
                {
                    if(_standby_mode)
                    {
                        /* we continue to want to be inactive */
                        UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
                        pl[@(M3UA_PARAM_TRAFFIC_MODE_TYPE)] = @(_as.trafficMode);
                        [self sendASPIA:NULL];
                    }
                    else
                    {
                       /* we want to turn active now active */
                        UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
                        pl[@(M3UA_PARAM_TRAFFIC_MODE_TYPE)] = @(_as.trafficMode);
                        [self sendASPAC:NULL];
                    }
                }
                break;
            case M3UA_STATUS_IS:
                if(self.logLevel <= UMLOG_DEBUG)
                {
                    [self logDebug:@"linktest_timer_fires we are in state M3UA_STATUS_IS"];
                }
                if(_aspup_received>0)
                {
                    if(_as.send_aspac)
                    {
                        /* Lets send ASPAC or ASPIA */
                        if(_standby_mode)
                        {
                            UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
                            pl[@(M3UA_PARAM_TRAFFIC_MODE_TYPE)] = @(_as.trafficMode);
                            [self sendASPIA:NULL];
                        }
                        else
                        {
                            UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
                            pl[@(M3UA_PARAM_TRAFFIC_MODE_TYPE)] = @(_as.trafficMode);
                            [self sendASPAC:pl];
                        }
                    }
                }
                break;
            default:
                break;
        }
        if(_linktest_timer_value > 0)
        {
            if(self.logLevel <= UMLOG_DEBUG)
            {
                [self logDebug:@"restarting linktest timers"];
            }
            [_linktest_timer start];
        }
    }
    @finally
    {
        ummutex_unlock(_aspLock);
    }
}

- (void)startBeatTimer
{
    [_layerHistory addLogEntry:@"startBeatTimer"];
    [_beatTimer start];
}

- (void)stopBeatTimer
{
    [_layerHistory addLogEntry:@"stopBeatTimer"];
    [_beatTimer stop];
}


- (void)beatTimerEvent:(id)parameter
{
    if(self.m3ua_asp_status == M3UA_STATUS_IS)
    {
        if(_unacknowledgedBeats > _beatMaxOutstanding)
        {
            [self powerOff:@"max-outstanding-beats reached"];
        }
        else
        {
            NSString *str = [[NSDate date]stringValue];
            NSData *data = [str dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES];
            UMSynchronizedSortedDictionary *pl = [[UMSynchronizedSortedDictionary alloc]init];
            [self setParam:pl identifier:M3UA_PARAM_HEARTBEAT_DATA value:data];
            [self sendBEAT:pl];
            _unacknowledgedBeats++;
        }
    }
}
@end



