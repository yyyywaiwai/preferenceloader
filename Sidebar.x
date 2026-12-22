#import "prefs.h"

static NSString *const PLFooterKind = @"PreferenceLoader.SettingsFooter";
static const CGFloat PLRowHeight = 52.5;

@interface PSListController (PLNavigation)
- (void)lazyLoadBundle:(PSSpecifier *)specifier;
- (PSViewController *)controllerForSpecifier:(PSSpecifier *)specifier;
@end

static UIImage *PLIcon(PSSpecifier *specifier) {
	UIImage *image = [specifier propertyForKey:PSIconImageKey];
	if (![image isKindOfClass:UIImage.class]) {
		NSString *icon = [specifier propertyForKey:PSBundleIconPathKey];
		NSString *path = [specifier propertyForKey:PSLazilyLoadedBundleKey];
		NSBundle *bundle = path ? [NSBundle bundleWithPath:path] : specifier.preferenceLoaderBundle;
		image = [icon isKindOfClass:NSString.class] && bundle ? [UIImage imageNamed:icon inBundle:bundle compatibleWithTraitCollection:nil] : nil;
	}
	if (!image) return [UIImage systemImageNamed:@"gearshape.fill" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22]];
	CGRect bounds = CGRectMake(0, 0, 28, 28);
	UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:bounds.size];
	return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
		[[UIBezierPath bezierPathWithRoundedRect:bounds cornerRadius:6.5] addClip];
		[image drawInRect:bounds];
	}];
}

static void PLAddDisclosure(UIButton *button) {
	UIImageSymbolConfiguration *symbol = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
	UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.forward" withConfiguration:symbol]];
	arrow.tintColor = UIColor.tertiaryLabelColor;
	arrow.translatesAutoresizingMaskIntoConstraints = NO;
	[button addSubview:arrow];
	[arrow.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-17].active = YES;
	[arrow.centerYAnchor constraintEqualToAnchor:button.centerYAnchor].active = YES;
	if (!button.tag) return;
	UIView *line = [UIView new];
	line.backgroundColor = UIColor.separatorColor;
	line.translatesAutoresizingMaskIntoConstraints = NO;
	[button addSubview:line];
	[NSLayoutConstraint activateConstraints:@[
		[line.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:56],
		[line.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-16],
		[line.topAnchor constraintEqualToAnchor:button.topAnchor],
		[line.heightAnchor constraintEqualToConstant:1]
	]];
}

@interface PLSidebarController : PSListController {
	__weak UICollectionView *_sidebar;
	__weak UIViewController *_owner;
	__weak PSViewController *_pane;
	NSCollectionLayoutBoundarySupplementaryItem *_footer;
	__weak UICollectionViewCompositionalLayout *_footerLayout;
	NSIndexPath *_nativeSelection;
	BOOL _restoreBottom;
	UIStackView *_rows;
}
- (instancetype)initWithSidebar:(UICollectionView *)sidebar;
- (void)attachToFooter:(UICollectionReusableView *)footer;
- (void)updateFooter;
- (void)didAttachPane:(PSViewController *)pane;
- (void)didClosePane:(PSViewController *)pane;
@end

@implementation PLSidebarController
- (instancetype)initWithSidebar:(UICollectionView *)sidebar {
	if ((self = [super init])) {
		_sidebar = sidebar;
		UIResponder *responder = sidebar;
		while (responder && ![responder isKindOfClass:UIViewController.class]) responder = responder.nextResponder;
		_owner = (UIViewController *)responder;
		_specifiers = [self preferenceLoaderSpecifiers];
		if (_specifiers.count) {
			NSCollectionLayoutSize *size = [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1]
			    heightDimension:[NSCollectionLayoutDimension estimatedDimension:_specifiers.count * PLRowHeight + 10]];
			_footer = [NSCollectionLayoutBoundarySupplementaryItem boundarySupplementaryItemWithLayoutSize:size
			    elementKind:PLFooterKind alignment:NSRectAlignmentBottom];
		}
	}
	return self;
}

// SwiftUI reuses the sidebar for search results; do not append unrelated tweaks there.
- (void)updateFooter {
	if (!_footer) return;
	UISearchController *search = _owner.navigationItem.searchController;
	BOOL visible = !(search.active && search.searchBar.searchTextField.hasText);
	// SwiftUI can reselect the underlying system pane after an appearance change.
	if (visible && _pane && _nativeSelection && [_sidebar.indexPathsForSelectedItems containsObject:_nativeSelection])
		[_sidebar deselectItemAtIndexPath:_nativeSelection animated:NO];
	UICollectionViewCompositionalLayout *layout = (id)_sidebar.collectionViewLayout;
	UICollectionViewCompositionalLayout *desired = visible ? layout : nil;
	if (_footerLayout == desired) return;
	if (![layout isKindOfClass:UICollectionViewCompositionalLayout.class]) return;
	_footerLayout = desired;
	UICollectionViewCompositionalLayoutConfiguration *config = layout.configuration;
	NSMutableArray *items = [config.boundarySupplementaryItems mutableCopy];
	for (NSCollectionLayoutBoundarySupplementaryItem *item in config.boundarySupplementaryItems) {
		if ([item.elementKind isEqualToString:PLFooterKind]) [items removeObject:item];
	}
	if (visible) [items addObject:_footer];
	config.boundarySupplementaryItems = items;
	layout.configuration = config;
}

- (void)attachToFooter:(UICollectionReusableView *)footer {
	if (_rows.superview == footer) return;
	UISplitViewController *split = _owner.splitViewController;
	BOOL grouped = !split || split.collapsed;
	if (!_rows) {
		_rows = [UIStackView new];
		_rows.axis = UILayoutConstraintAxisVertical;
		_rows.translatesAutoresizingMaskIntoConstraints = NO;
		if (grouped) {
			_rows.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
			_rows.layer.cornerRadius = PLRowHeight / 2;
			_rows.layer.cornerCurve = kCACornerCurveContinuous;
			_rows.clipsToBounds = YES;
		}
		for (PSSpecifier *specifier in _specifiers) {
			UIButtonConfiguration *style = [UIButtonConfiguration plainButtonConfiguration];
			style.title = specifier.name;
			style.image = PLIcon(specifier);
			style.imagePadding = grouped ? 14 : 8;
			style.contentInsets = NSDirectionalEdgeInsetsMake(12, 14, 12, grouped ? 36 : 14);
			style.cornerStyle = grouped ? UIButtonConfigurationCornerStyleFixed : UIButtonConfigurationCornerStyleCapsule;
			UIButton *button = [UIButton buttonWithConfiguration:style primaryAction:nil];
			button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
			button.accessibilityIdentifier = [@"PreferenceLoader." stringByAppendingString:specifier.name];
			button.tag = _rows.arrangedSubviews.count;
			if (grouped) PLAddDisclosure(button);
			button.configurationUpdateHandler = ^(UIButton *row) {
				UIButtonConfiguration *config = row.configuration;
				config.baseForegroundColor = row.selected ? UIColor.whiteColor : UIColor.labelColor;
				config.background.backgroundColor = row.selected ? UIColor.systemBlueColor :
				    (row.highlighted ? UIColor.systemFillColor : UIColor.clearColor);
				row.configuration = config;
			};
			[button.heightAnchor constraintGreaterThanOrEqualToConstant:PLRowHeight].active = YES;
			[button addTarget:self action:@selector(openPreference:) forControlEvents:UIControlEventPrimaryActionTriggered];
			[_rows addArrangedSubview:button];
		}
	}
	[footer addSubview:_rows];
	// The bottom search bar intercepts taps 40 pt above the safe area.
	CGFloat bottom = grouped && !_owner.navigationController.toolbarHidden ? 50 : 10;
	[NSLayoutConstraint activateConstraints:@[
		[_rows.topAnchor constraintEqualToAnchor:footer.topAnchor constant:grouped ? 15 : 0],
		[_rows.leadingAnchor constraintEqualToAnchor:footer.leadingAnchor constant:16],
		[_rows.trailingAnchor constraintEqualToAnchor:footer.trailingAnchor constant:-16],
		[_rows.bottomAnchor constraintEqualToAnchor:footer.bottomAnchor constant:-bottom]
	]];
}

- (void)openPreference:(UIButton *)sender {
	UISplitViewController *split = _owner.splitViewController;
	UINavigationController *navigation = _owner.navigationController;
	BOOL expanded = split && !split.collapsed;
	if (expanded) {
		UIViewController *secondary = [split viewControllerForColumn:UISplitViewControllerColumnSecondary];
		navigation = [secondary isKindOfClass:UINavigationController.class] ? (id)secondary : secondary.navigationController;
	}
	if (!navigation || navigation.transitionCoordinator || (NSUInteger)sender.tag >= _specifiers.count) return;

	PSSpecifier *specifier = _specifiers[sender.tag];
	PSViewController *controller = nil;
	@try {
		if ([specifier propertyForKey:PSLazilyLoadedBundleKey]) [self lazyLoadBundle:specifier];
		controller = [self controllerForSpecifier:specifier];
	} @catch (NSException *exception) {
		NSLog(@"PreferenceLoader: failed to open %@ (%@)", specifier.name, exception.name);
	}
	if (!controller) {
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:specifier.name
		    message:@"Could not load this preference pane." preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
		[navigation presentViewController:alert animated:YES completion:nil];
		return;
	}
	if (!controller.title) controller.title = specifier.name;

	// Preserve the native stack, but replace the previous tweak and any subpanes.
	NSArray *stack = navigation.viewControllers;
	UIViewController *page = _pane;
	while (page.parentViewController && page.parentViewController != navigation) page = page.parentViewController;
	NSUInteger index = page ? [stack indexOfObjectIdenticalTo:page] : NSNotFound;
	_pane = controller;
	_restoreBottom = !expanded && !navigation.toolbarHidden &&
	    CGRectGetMaxY(_sidebar.bounds) >= _sidebar.contentSize.height + _sidebar.adjustedContentInset.bottom - 1;
	if (expanded) {
		NSIndexPath *selection = _sidebar.indexPathsForSelectedItems.firstObject;
		if (selection) {
			_nativeSelection = selection;
			[_sidebar deselectItemAtIndexPath:selection animated:NO];
		}
		for (UIButton *row in _rows.arrangedSubviews) row.selected = (row == sender);
	}
	if (index != NSNotFound && index > 0) {
		[navigation popToViewController:stack[index - 1] animated:NO];
		// Let SwiftUI finish removing the old hosting controller before the next push.
		dispatch_async(dispatch_get_main_queue(), ^{
			if (self->_pane == controller) [navigation pushViewController:controller animated:NO];
		});
	} else {
		[navigation pushViewController:controller animated:!expanded];
	}
}

- (void)didAttachPane:(PSViewController *)pane {
	UINavigationController *nav = pane.navigationController;
	if (_pane != pane || nav != _owner.navigationController) return;
	NSArray<UIViewController *> *stack = nav.viewControllers;
	// Collapsed SwiftUI inserts an empty detail between Settings and the hosted pane.
	if (stack.count < 3 || stack[stack.count - 3] != _owner || stack.lastObject != pane.parentViewController) return;
	void (^finish)(id<UIViewControllerTransitionCoordinatorContext>) = ^(id<UIViewControllerTransitionCoordinatorContext> context) {
		if (context.isCancelled || ![nav.viewControllers isEqualToArray:stack]) return;
		NSMutableArray *pages = [stack mutableCopy];
		[pages removeObjectAtIndex:pages.count - 2];
		[nav setViewControllers:pages animated:NO];
	};
	if (![nav.transitionCoordinator animateAlongsideTransition:nil completion:finish]) finish(nil);
}

- (void)didClosePane:(PSViewController *)pane {
	if (pane && pane != _pane) return;
	_pane = nil;
	// Hiding the toolbar while the pane is open clamps the list's scroll position.
	if (pane && _restoreBottom)
		[_sidebar scrollRectToVisible:CGRectMake(0, _sidebar.contentSize.height - 1, 1, 1) animated:NO];
	_restoreBottom = NO;
	for (UIButton *row in _rows.arrangedSubviews) row.selected = NO;
	if (pane && _nativeSelection && !_sidebar.indexPathsForSelectedItems.count &&
	    _nativeSelection.section < _sidebar.numberOfSections &&
	    _nativeSelection.item < [_sidebar numberOfItemsInSection:_nativeSelection.section]) {
		[_sidebar selectItemAtIndexPath:_nativeSelection animated:NO scrollPosition:UICollectionViewScrollPositionNone];
	}
	_nativeSelection = nil;
}
@end

@interface PLSidebarCollectionView : UICollectionView
@property (nonatomic, strong) PLSidebarController *pl_sidebar;
@end

%group SidebarDataSource
%hook PLSidebarDataSource
- (void)collectionView:(PLSidebarCollectionView *)view didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
	[view.pl_sidebar didClosePane:nil];
	%orig;
}

- (UICollectionReusableView *)collectionView:(PLSidebarCollectionView *)view viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
	if (![kind isEqualToString:PLFooterKind]) return %orig;
	UICollectionReusableView *footer = [view dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:kind forIndexPath:indexPath];
	[view.pl_sidebar attachToFooter:footer];
	return footer;
}
%end
%end

%hook PSViewController
- (void)didMoveToParentViewController:(UIViewController *)parent {
	%orig;
	PLSidebarController *loader = (id)[self parentController];
	if (![loader isKindOfClass:PLSidebarController.class]) return;
	if (parent) [loader didAttachPane:self];
	else [loader didClosePane:self];
}
%end

%hook PLSidebarCollectionView
%property (nonatomic, strong) PLSidebarController *pl_sidebar;

- (void)didMoveToWindow {
	%orig;
	PLSidebarCollectionView *view = self;
	if (!view.window || view.pl_sidebar) return;
	Class source = [view.dataSource class];
	if (!source || !strstr(class_getName(source), "SettingsSidebarListItemIdentifier")) return;
	if (![view.collectionViewLayout isKindOfClass:UICollectionViewCompositionalLayout.class]) return;
	if (![source instancesRespondToSelector:@selector(collectionView:viewForSupplementaryElementOfKind:atIndexPath:)] ||
	    ![source instancesRespondToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) return;

	static Class sidebarSource;
	if (!sidebarSource) {
		sidebarSource = source;
		%init(SidebarDataSource, PLSidebarDataSource = source);
	}
	if (source != sidebarSource) return;

	// A layout-wide footer scrolls with the list without changing SwiftUI's section or item indices.
	view.pl_sidebar = [[PLSidebarController alloc] initWithSidebar:view];
	if (!view.pl_sidebar.specifiers.count) return;
	[view registerClass:UICollectionReusableView.class forSupplementaryViewOfKind:PLFooterKind withReuseIdentifier:PLFooterKind];
	[view.pl_sidebar updateFooter];
}

- (void)layoutSubviews {
	%orig;
	[[(PLSidebarCollectionView *)self pl_sidebar] updateFooter];
}
%end

%ctor {
	if (@available(iOS 27.0, *)) {
		%init(PLSidebarCollectionView = NSClassFromString(@"SwiftUI.UpdateCoalescingCollectionView") ?: UICollectionView.class);
	}
}
