#ifndef Hotd0gShim_h
#define Hotd0gShim_h

#import <Foundation/Foundation.h>

void hd_set_logger(void (^ _Nullable log)(NSString * _Nullable line));

NSDictionary * _Nonnull hd_connect(void);
NSDictionary * _Nonnull hd_grant(NSString * _Nonnull path);

NSDictionary * _Nonnull hd_status(NSString * _Nonnull path);
NSDictionary * _Nonnull hd_list(NSString * _Nonnull path);
NSDictionary * _Nonnull hd_read(NSString * _Nonnull path, unsigned long long offset, unsigned long long maxBytes);

NSDictionary * _Nonnull hd_identity(void);

NSDictionary * _Nonnull hd_fid_grant(NSString * _Nonnull path);
NSDictionary * _Nonnull hd_photos_grant(NSString * _Nonnull path);

#endif /* Hotd0gShim_h */
