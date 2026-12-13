// Acidus experimental browser appearance layer
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static const NSInteger kEffectTag = 0xA6D126;
static char kToolbarOnce;
static char kAddressOnce;
static IMP oldAddressLayout = NULL;
static IMP oldContainerDidLoad = NULL;
static IMP oldToolbarLayout = NULL;

static id ivarObject(id obj, const char *name) {
  if (!obj) return nil;
  Ivar i = class_getInstanceVariable(object_getClass(obj), name);
  return i ? object_getIvar(obj, i) : nil;
}

static UIVisualEffect *modernMaterial(void) {
  Class c = NSClassFromString(@"UIGlassEffect");
  if (c) {
    id fx = [[c alloc] init];
    if ([fx isKindOfClass:[UIVisualEffect class]]) return fx;
  }
  return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
}

static void addGlass(UIView *v, CGFloat radius) {
  if (!v) return;
  UIView *old = [v viewWithTag:kEffectTag];
  if (!old) {
    UIVisualEffectView *bg = [[UIVisualEffectView alloc] initWithEffect:modernMaterial()];
    bg.tag = kEffectTag;
    bg.userInteractionEnabled = NO;
    bg.accessibilityElementsHidden = YES;
    bg.frame = v.bounds;
    bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [v insertSubview:bg atIndex:0];
    old = bg;
  }
  old.frame = v.bounds;
  old.layer.cornerRadius = radius;
  old.layer.cornerCurve = kCACornerCurveContinuous;
  old.clipsToBounds = YES;
  v.backgroundColor = UIColor.clearColor;
  v.layer.cornerRadius = radius;
  v.layer.cornerCurve = kCACornerCurveContinuous;
}

static void styleAddress(id obj) {
  UIView *pill = ivarObject(obj, "containerView");
  if (![pill isKindOfClass:[UIView class]]) return;
  addGlass(pill, 24);
  if (objc_getAssociatedObject(obj, &kAddressOnce)) return;
  objc_setAssociatedObject(obj, &kAddressOnce, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
  UIView *shadow = ivarObject(obj, "shadowView");
  if ([shadow isKindOfClass:[UIView class]]) shadow.hidden = YES;
  UITextField *field = ivarObject(obj, "textField");
  if ([field isKindOfClass:[UITextField class]]) {
    field.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    field.textColor = UIColor.labelColor;
    field.tintColor = UIColor.systemBlueColor;
  }
  UILabel *domain = ivarObject(obj, "domainLabel");
  if ([domain isKindOfClass:[UILabel class]]) {
    domain.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    domain.textColor = UIColor.labelColor;
  }
}

static void replacementAddressLayout(id self, SEL sel) {
  if (oldAddressLayout) ((void (*)(id, SEL))oldAddressLayout)(self, sel);
  styleAddress(self);
}

static void styleToolbar(id obj) {
  if (![obj isKindOfClass:[UIToolbar class]]) return;
  UIToolbar *bar = (UIToolbar *)obj;
  if (!objc_getAssociatedObject(bar, &kToolbarOnce)) {
    objc_setAssociatedObject(bar, &kToolbarOnce, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    bar.translucent = YES;
    bar.tintColor = UIColor.labelColor;
    UIImage *blank = [[UIImage alloc] init];
    [bar setBackgroundImage:blank forToolbarPosition:UIToolbarPositionAny barMetrics:UIBarMetricsDefault];
    [bar setShadowImage:blank forToolbarPosition:UIToolbarPositionAny];
    bar.layer.shadowColor = UIColor.blackColor.CGColor;
    bar.layer.shadowOpacity = 0.12;
    bar.layer.shadowRadius = 12;
    bar.layer.shadowOffset = CGSizeMake(0, 3);
  }
  addGlass(bar, 26);
}
static void replacementToolbarLayout(id self, SEL sel) {
  if (oldToolbarLayout) ((void (*)(id, SEL))oldToolbarLayout)(self, sel);
  styleToolbar(self);
}
static void replacementContainerDidLoad(id self, SEL sel) {
  if (oldContainerDidLoad) ((void (*)(id, SEL))oldContainerDidLoad)(self, sel);
  id content = ivarObject(self, "contentView");
  styleToolbar(ivarObject(content, "toolbar"));
}

static BOOL addressInstalled = NO;
static BOOL toolbarInstalled = NO;
static BOOL containerInstalled = NO;

static void installHooks(void) {
  Class address = objc_getClass("_TtC4Mata17BrowserAddressBar");
  if (address && !addressInstalled) {
    Method m = class_getInstanceMethod(address, @selector(layoutSubviews));
    if (m) {
      oldAddressLayout = method_setImplementation(m, (IMP)replacementAddressLayout);
      addressInstalled = YES;
    }
  }
  Class toolbar = objc_getClass("_TtC4Mata14BrowserToolbar");
  if (toolbar && !toolbarInstalled) {
    SEL sel = @selector(layoutSubviews);
    oldToolbarLayout = class_getMethodImplementation(class_getSuperclass(toolbar), sel);
    if (class_addMethod(toolbar, sel, (IMP)replacementToolbarLayout, "v@:")) toolbarInstalled = YES;
  }
  Class container = objc_getClass("_TtC4Mata30BrowserContainerViewController");
  if (container && !containerInstalled) {
    Method m = class_getInstanceMethod(container, @selector(viewDidLoad));
    if (m) {
      oldContainerDidLoad = method_setImplementation(m, (IMP)replacementContainerDidLoad);
      containerInstalled = YES;
    }
  }
}

__attribute__((constructor)) static void patchEntry(void) {
  installHooks();
  dispatch_async(dispatch_get_main_queue(), ^{ installHooks(); });
}
