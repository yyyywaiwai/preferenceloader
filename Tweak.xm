#import <Preferences/Preferences.h>
#import <dlfcn.h>

#import "prefs.h"

#define DEBUG_TAG "PreferenceLoader"
#import "debug.h"

/* {{{ Imports (Preferences.framework) */
// Weak (3.2+, dlsym)
static NSString * const *pPSTableCellUseEtchedAppearanceKey = NULL;
/* }}} */

/* {{{ UIDevice 3.2 Additions */
@interface UIDevice (iPad)
- (BOOL)isWildcat;
@end
/* }}} */

/* {{{ Locals */
static BOOL _Firmware_lt_60 = NO;
/* }}} */

static NSMutableArray *_loadedSpecifiers = nil;
static NSInteger _extraPrefsGroupSectionID = 0;

/* {{{ iPad Hooks */
%group iPad
%hook PrefsListController
- (NSString *)tableView:(UITableView *)view titleForHeaderInSection:(NSInteger)section {
	if([_loadedSpecifiers count] == 0) return %orig;
	if(section == _extraPrefsGroupSectionID) return _Firmware_lt_60 ? @"Extensions" : NULL;
	return %orig;
}

- (CGFloat)tableView:(UITableView *)view heightForHeaderInSection:(NSInteger)section {
	if([_loadedSpecifiers count] == 0) return %orig;
	if(section == _extraPrefsGroupSectionID) return _Firmware_lt_60 ? 22.0f : 10.f;
	return %orig;
}
%end
%end
/* }}} */

%hook PrefsListController
- (id)specifiers {
	bool first = (MSHookIvar<id>(self, "_specifiers") == nil);
	if(first) {
		PLLog(@"initial invocation for -specifiers");
		%orig;
		_loadedSpecifiers = [(PSListController *)self preferenceLoaderSpecifiers];
		if(pPSTableCellUseEtchedAppearanceKey && [UIDevice instancesRespondToSelector:@selector(isWildcat)] && [[UIDevice currentDevice] isWildcat])
			for(PSSpecifier *specifier in _loadedSpecifiers)
				[specifier setProperty:@YES forKey:*pPSTableCellUseEtchedAppearanceKey];

		if([_loadedSpecifiers count] > 0) {
			PLLog(@"so we gots us some specifiers! that's awesome! let's add them to the list...");
			PSSpecifier *groupSpecifier = [PSSpecifier groupSpecifierWithName:_Firmware_lt_60 ? @"Extensions" : nil];
			[_loadedSpecifiers insertObject:groupSpecifier atIndex:0];
			NSMutableArray *_specifiers = MSHookIvar<NSMutableArray *>(self, "_specifiers");
			PLLog(@"_specifiers = %@", _specifiers);
			// Log type
			PLLog(@"_specifiers type = %s", class_getName([_specifiers class]));
			if (@available(iOS 18.0, *)) {
				_specifiers = [_specifiers mutableCopy];
			}
			NSInteger group, row;
			NSInteger firstindex;
			PSListController *root = (PSListController *)self;
			if ([root getGroup:&group row:&row ofSpecifierID:_Firmware_lt_60 ? @"General" : @"TWITTER"]) {
				firstindex = [root indexOfGroup:group] + [[root specifiersInGroup:group] count];
				PLLog(@"Adding to the end of group %ld at index %ld", (long)group, (long)firstindex);
			} else {
				firstindex = [_specifiers count];
				PLLog(@"Adding to the end of entire list");
			}
			NSIndexSet *indices = [NSIndexSet indexSetWithIndexesInRange:NSMakeRange(firstindex, [_loadedSpecifiers count])];
			[_specifiers insertObjects:_loadedSpecifiers atIndexes:indices];
			if (@available(iOS 18.0, *)) {
				MSHookIvar<id>(self, "_specifiers") = _specifiers;
			}
			PLLog(@"getting group index");
			NSUInteger groupIndex = 0;
			for(PSSpecifier *spec in _specifiers) {
				if(spec.cellType != PSGroupCell) continue;
				if(spec == groupSpecifier) break;
				++groupIndex;
			}
			_extraPrefsGroupSectionID = groupIndex;
			PLLog(@"group index is %ld", (long)_extraPrefsGroupSectionID);
		}
	}
	return MSHookIvar<id>(self, "_specifiers");
}
%end

%ctor {
	if (@available(iOS 27.0, *)) return; // The root list is now a SwiftUI sidebar.
	Class targetRootClass = objc_getClass("PSUIPrefsListController");
	if (targetRootClass == Nil) {
		targetRootClass = objc_getClass("PrefsListController");
	}
	if (targetRootClass == Nil) {
		targetRootClass = objc_getClass("PSGGeneralController");
	}
	if (!targetRootClass) return;
	PLLog(@"targetRootClass = %s", class_getName(targetRootClass));
	%init(PrefsListController = targetRootClass);

	_Firmware_lt_60 = kCFCoreFoundationVersionNumber < 793.00;
	if(([UIDevice instancesRespondToSelector:@selector(isWildcat)] && [[UIDevice currentDevice] isWildcat]))
		%init(iPad, PrefsListController = targetRootClass);

	void *preferencesHandle = dlopen("/System/Library/PrivateFrameworks/Preferences.framework/Preferences", RTLD_LAZY | RTLD_NOLOAD);
	if(preferencesHandle) {
		pPSTableCellUseEtchedAppearanceKey = (NSString * const *)dlsym(preferencesHandle, "PSTableCellUseEtchedAppearanceKey");
		dlclose(preferencesHandle);
	}
}
