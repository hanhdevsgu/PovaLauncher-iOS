#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface PovaLaptopKeyboardView : UIView

@property(nonatomic, copy, nullable) void (^onRequestClose)(void);

- (void)clearPreviewBuffer;

@end

NS_ASSUME_NONNULL_END
