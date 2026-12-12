#ifndef pathleak_h
#define pathleak_h

#import <Foundation/Foundation.h>

NSArray<NSString *> *pathleak(NSString *filter, uint64_t max_inode);

#endif /* pathleak_h */
