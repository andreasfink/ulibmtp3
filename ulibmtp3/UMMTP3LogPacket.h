//
//  UMMTP3LogPacket.h
//  ulibmtp3
//
//  Created by Andreas Fink on 24.11.2026.
//

#import <ulib/ulib.h>

typedef enum UMMTP3LogPacket_enum
{
    UMMTP3LogPacket_INSTANCE            = 1,
    UMMTP3LogPacket_MTP3_INSTANCE       = 2,
    UMMTP3LogPacket_LINKSET             = 3,
    UMMTP3LogPacket_DIRECTION           = 4,
    UMMTP3LogPacket_OPC                 = 5,
    UMMTP3LogPacket_DPC                 = 6,
    UMMTP3LogPacket_NI                  = 7,
    UMMTP3LogPacket_SI                  = 8,
    UMMTP3LogPacket_SLC                 = 9,
    UMMTP3LogPacket_SLS                 = 10,
    UMMTP3LogPacket_PRIORITY            = 11,
    UMMTP3LogPacket_PACKET_TYPE         = 12,
    UMMTP3LogPacket_AFFECTED_POINTCODES = 13,
    UMMTP3LogPacket_PAYLOAD             = 14,
    UMMTP3LogPacket_RAW                 = 15,
    UMMTP3LogPacket_NETWORK_APPEARANCE  = 16,
    UMMTP3LogPacket_CORRELATION_ID      = 17,
    UMMTP3LogPacket_ROUTING_CONTEXT     = 18,
    UMMTP3LogPacket_ERROR               = 19,


} UMMTP3LogPacket_enum;

@interface UMMTP3LogPacket : UMASN1Sequence
{
    UMASN1UTF8String    *_instance;
    UMASN1UTF8String    *_mtp3_instance;
    UMASN1UTF8String    *_linkset;
    UMASN1UTF8String    *_direction;
    UMASN1Integer       *_opc;
    UMASN1Integer       *_dpc;
    UMASN1Integer       *_ni;
    UMASN1Integer       *_si;
    UMASN1Integer       *_slc;
    UMASN1Integer       *_sls;
    UMASN1Integer       *_priority;
    UMASN1UTF8String    *_packetType;
    UMASN1UTF8String    *_affectedPointcodes;
    UMASN1OctetString   *_payload;
    UMASN1OctetString   *_raw;
    UMASN1Integer       *_networkAppearance;
    UMASN1Integer       *_correlationId;
    UMASN1OctetString   *_routingContext;
    UMASN1UTF8String    *_error;

}

@property(readwrite,strong,atomic)  UMASN1UTF8String    *instance;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *mtp3_instance;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *linkset;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *direction;
@property(readwrite,strong,atomic)  UMASN1Integer       *opc;
@property(readwrite,strong,atomic)  UMASN1Integer       *dpc;
@property(readwrite,strong,atomic)  UMASN1Integer       *ni;
@property(readwrite,strong,atomic)  UMASN1Integer       *si;
@property(readwrite,strong,atomic)  UMASN1Integer       *slc;
@property(readwrite,strong,atomic)  UMASN1Integer       *sls;
@property(readwrite,strong,atomic)  UMASN1Integer       *priority;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *packetType;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *affectedPointcodes;
@property(readwrite,strong,atomic)  UMASN1OctetString   *payload;
@property(readwrite,strong,atomic)  UMASN1OctetString   *raw;
@property(readwrite,strong,atomic)  UMASN1Integer       *networkAppearance;
@property(readwrite,strong,atomic)  UMASN1Integer       *correlationId;
@property(readwrite,strong,atomic)  UMASN1OctetString   *routingContext;
@property(readwrite,strong,atomic)  UMASN1UTF8String   *error;

@end

