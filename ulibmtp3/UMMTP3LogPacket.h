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
    UMMTP3LogPacket_PRIORITY            = 10,
    UMMTP3LogPacket_PACKET_TYPE         = 11,
    UMMTP3LogPacket_AFFECTED_POINTCODES = 12,
    UMMTP3LogPacket_PAYLOAD             = 13,
    UMMTP3LogPacket_RAW                 = 14,
} UMMTP3LogPacket_enum;

@interface UMMTP3LogPacket : UMASN1Sequence
{
    UMASN1UTF8String    *_instance;
    UMASN1UTF8String    *_mtp3_instance;
    UMASN1UTF8String    *_linkset;
    UMASN1Integer       *_direction;
    UMASN1Integer       *_opc;
    UMASN1Integer       *_dpc;
    UMASN1Integer       *_ni;
    UMASN1Integer       *_si;
    UMASN1Integer       *_slc;
    UMASN1Integer       *_priority;
    UMASN1UTF8String    *_packetType;
    UMASN1UTF8String    *_affectedPointcodes;
    UMASN1OctetString   *_payload;
    UMASN1OctetString   *_raw;
}

@property(readwrite,strong,atomic)  UMASN1UTF8String    *instance;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *mtp3_instance;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *linkset;
@property(readwrite,strong,atomic)  UMASN1Integer       *direction;
@property(readwrite,strong,atomic)  UMASN1Integer       *opc;
@property(readwrite,strong,atomic)  UMASN1Integer       *dpc;
@property(readwrite,strong,atomic)  UMASN1Integer       *ni;
@property(readwrite,strong,atomic)  UMASN1Integer       *si;
@property(readwrite,strong,atomic)  UMASN1Integer       *slc;
@property(readwrite,strong,atomic)  UMASN1Integer       *priority;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *packeType;
@property(readwrite,strong,atomic)  UMASN1UTF8String    *affectedPointcodes;
@property(readwrite,strong,atomic)  UMASN1OctetString   *payload;
@property(readwrite,strong,atomic)  UMASN1OctetString   *raw;

@end

