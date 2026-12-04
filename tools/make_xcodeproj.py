#!/usr/bin/env python3
"""Writes WellTogether.xcodeproj (objectVersion 77, synchronized folders, Firebase via SPM)."""
import hashlib, os, sys

ROOT = sys.argv[1]
PROJ = os.path.join(ROOT, "WellTogether.xcodeproj")

def oid(name: str) -> str:
    return hashlib.md5(("WellTogether:" + name).encode()).hexdigest()[:24].upper()

# ---- IDs
PROJECT = oid("project")
MAIN_GROUP = oid("maingroup")
PRODUCTS_GROUP = oid("productsgroup")
APP_REF = oid("app.product")
SYNC_GROUP = oid("sync.WellTogether")
SYNC_EXC = oid("sync.exceptions")
TARGET = oid("target")
SOURCES = oid("phase.sources")
FRAMEWORKS = oid("phase.frameworks")
RESOURCES = oid("phase.resources")
PKG_REF = oid("pkg.firebase")
PRODUCTS = ["FirebaseCore", "FirebaseAuth", "FirebaseFirestore"]
PROD_DEP = {p: oid("dep." + p) for p in PRODUCTS}
BUILD_FILE = {p: oid("bf." + p) for p in PRODUCTS}
CL_PROJECT = oid("cl.project"); CL_TARGET = oid("cl.target")
PROJ_DEBUG = oid("cfg.project.debug"); PROJ_RELEASE = oid("cfg.project.release")
TGT_DEBUG = oid("cfg.target.debug"); TGT_RELEASE = oid("cfg.target.release")

common_project = {
    "ALWAYS_SEARCH_USER_PATHS": "NO",
    "CLANG_ANALYZER_NONNULL": "YES",
    "CLANG_ENABLE_MODULES": "YES",
    "CLANG_ENABLE_OBJC_ARC": "YES",
    "COPY_PHASE_STRIP": "NO",
    "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "GCC_NO_COMMON_BLOCKS": "YES",
    "GCC_WARN_ABOUT_RETURN_TYPE": "YES_ERROR",
    "GCC_WARN_UNINITIALIZED_AUTOS": "YES_AGGRESSIVE",
    "IPHONEOS_DEPLOYMENT_TARGET": "26.0",
    "MTL_FAST_MATH": "YES",
    "SDKROOT": "iphoneos",
}
project_debug = dict(common_project, **{
    "DEBUG_INFORMATION_FORMAT": "dwarf",
    "ENABLE_TESTABILITY": "YES",
    "GCC_DYNAMIC_NO_PIC": "NO",
    "GCC_OPTIMIZATION_LEVEL": "0",
    "GCC_PREPROCESSOR_DEFINITIONS": '("DEBUG=1", "$(inherited)")',
    "MTL_ENABLE_DEBUG_INFO": "INCLUDE_SOURCE",
    "ONLY_ACTIVE_ARCH": "YES",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS": '"DEBUG $(inherited)"',
    "SWIFT_OPTIMIZATION_LEVEL": '"-Onone"',
})
project_release = dict(common_project, **{
    "DEBUG_INFORMATION_FORMAT": '"dwarf-with-dsym"',
    "ENABLE_NS_ASSERTIONS": "NO",
    "MTL_ENABLE_DEBUG_INFO": "NO",
    "SWIFT_COMPILATION_MODE": "wholemodule",
    "VALIDATE_PRODUCT": "YES",
})
target_common = {
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "CODE_SIGN_STYLE": "Automatic",
    "CURRENT_PROJECT_VERSION": "1",
    "ENABLE_PREVIEWS": "YES",
    "GENERATE_INFOPLIST_FILE": "YES",
    "INFOPLIST_FILE": "WellTogether/Info.plist",
    "INFOPLIST_KEY_CFBundleDisplayName": "WellTogether",
    "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad": '"UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"',
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": '"UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"',
    "LD_RUNPATH_SEARCH_PATHS": '("$(inherited)", "@executable_path/Frameworks")',
    "MARKETING_VERSION": "1.0",
    "PRODUCT_BUNDLE_IDENTIFIER": "com.welltogether.app",
    "PRODUCT_NAME": '"$(TARGET_NAME)"',
    "SUPPORTED_PLATFORMS": '"iphoneos iphonesimulator"',
    "SUPPORTS_MACCATALYST": "NO",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "SWIFT_VERSION": "5.0",
    "TARGETED_DEVICE_FAMILY": '"1,2"',
}

def settings(d, indent):
    pad = "\t" * indent
    return "".join(f"{pad}{k} = {v};\n" for k, v in sorted(d.items()))

def q(s):  # quote if needed
    return s if s.replace("_", "").replace(".", "").isalnum() else f'"{s}"'

pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 77;
	objects = {{

/* Begin PBXBuildFile section */
""" + "".join(
    f"\t\t{BUILD_FILE[p]} /* {p} in Frameworks */ = {{isa = PBXBuildFile; productRef = {PROD_DEP[p]} /* {p} */; }};\n"
    for p in PRODUCTS) + f"""/* End PBXBuildFile section */

/* Begin PBXFileReference section */
		{APP_REF} /* WellTogether.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = WellTogether.app; sourceTree = BUILT_PRODUCTS_DIR; }};
/* End PBXFileReference section */

/* Begin PBXFileSystemSynchronizedBuildFileExceptionSet section */
		{SYNC_EXC} /* Exceptions for "WellTogether" folder in "WellTogether" target */ = {{
			isa = PBXFileSystemSynchronizedBuildFileExceptionSet;
			membershipExceptions = (
				Info.plist,
			);
			target = {TARGET} /* WellTogether */;
		}};
/* End PBXFileSystemSynchronizedBuildFileExceptionSet section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		{SYNC_GROUP} /* WellTogether */ = {{
			isa = PBXFileSystemSynchronizedRootGroup;
			exceptions = (
				{SYNC_EXC} /* Exceptions for "WellTogether" folder in "WellTogether" target */,
			);
			path = WellTogether;
			sourceTree = "<group>";
		}};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		{FRAMEWORKS} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
""" + "".join(f"\t\t\t\t{BUILD_FILE[p]} /* {p} in Frameworks */,\n" for p in PRODUCTS) + f"""			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{MAIN_GROUP} = {{
			isa = PBXGroup;
			children = (
				{SYNC_GROUP} /* WellTogether */,
				{PRODUCTS_GROUP} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{PRODUCTS_GROUP} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{APP_REF} /* WellTogether.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{TARGET} /* WellTogether */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {CL_TARGET} /* Build configuration list for PBXNativeTarget "WellTogether" */;
			buildPhases = (
				{SOURCES} /* Sources */,
				{FRAMEWORKS} /* Frameworks */,
				{RESOURCES} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				{SYNC_GROUP} /* WellTogether */,
			);
			name = WellTogether;
			packageProductDependencies = (
""" + "".join(f"\t\t\t\t{PROD_DEP[p]} /* {p} */,\n" for p in PRODUCTS) + f"""			);
			productName = WellTogether;
			productReference = {APP_REF} /* WellTogether.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{PROJECT} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 2600;
				LastUpgradeCheck = 2600;
				TargetAttributes = {{
					{TARGET} = {{
						CreatedOnToolsVersion = 26.0;
					}};
				}};
			}};
			buildConfigurationList = {CL_PROJECT} /* Build configuration list for PBXProject "WellTogether" */;
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {MAIN_GROUP};
			minimizedProjectReferenceProxies = 1;
			packageReferences = (
				{PKG_REF} /* XCRemoteSwiftPackageReference "firebase-ios-sdk" */,
			);
			preferredProjectObjectVersion = 77;
			productRefGroup = {PRODUCTS_GROUP} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{TARGET} /* WellTogether */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{RESOURCES} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{SOURCES} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{PROJ_DEBUG} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{settings(project_debug, 4)}			}};
			name = Debug;
		}};
		{PROJ_RELEASE} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{settings(project_release, 4)}			}};
			name = Release;
		}};
		{TGT_DEBUG} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{settings(target_common, 4)}			}};
			name = Debug;
		}};
		{TGT_RELEASE} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
{settings(target_common, 4)}			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{CL_PROJECT} /* Build configuration list for PBXProject "WellTogether" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{PROJ_DEBUG} /* Debug */,
				{PROJ_RELEASE} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{CL_TARGET} /* Build configuration list for PBXNativeTarget "WellTogether" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{TGT_DEBUG} /* Debug */,
				{TGT_RELEASE} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */

/* Begin XCRemoteSwiftPackageReference section */
		{PKG_REF} /* XCRemoteSwiftPackageReference "firebase-ios-sdk" */ = {{
			isa = XCRemoteSwiftPackageReference;
			repositoryURL = "https://github.com/firebase/firebase-ios-sdk";
			requirement = {{
				kind = upToNextMajorVersion;
				minimumVersion = 12.0.0;
			}};
		}};
/* End XCRemoteSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
""" + "".join(f"""		{PROD_DEP[p]} /* {p} */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {PKG_REF} /* XCRemoteSwiftPackageReference "firebase-ios-sdk" */;
			productName = {p};
		}};
""" for p in PRODUCTS) + f"""/* End XCSwiftPackageProductDependency section */
	}};
	rootObject = {PROJECT} /* Project object */;
}}
"""

os.makedirs(os.path.join(PROJ, "project.xcworkspace"), exist_ok=True)
open(os.path.join(PROJ, "project.pbxproj"), "w").write(pbx)
open(os.path.join(PROJ, "project.xcworkspace", "contents.xcworkspacedata"), "w").write(
"""<?xml version="1.0" encoding="UTF-8"?>
<Workspace
   version = "1.0">
   <FileRef
      location = "self:">
   </FileRef>
</Workspace>
""")

scheme_dir = os.path.join(PROJ, "xcshareddata", "xcschemes")
os.makedirs(scheme_dir, exist_ok=True)
ref = f"""BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{TARGET}"
               BuildableName = "WellTogether.app"
               BlueprintName = "WellTogether"
               ReferencedContainer = "container:WellTogether.xcodeproj">
            </BuildableReference>"""
scheme = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "2600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES"
      buildArchitectures = "Automatic">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <{ref}
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <{ref}
      </BuildableProductRunnable>
      <EnvironmentVariables>
         <EnvironmentVariable
            key = "WT_USE_EMULATOR"
            value = "1"
            isEnabled = "NO">
         </EnvironmentVariable>
         <EnvironmentVariable
            key = "WT_DATA_SOURCE"
            value = "firestore"
            isEnabled = "NO">
         </EnvironmentVariable>
      </EnvironmentVariables>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <{ref}
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
open(os.path.join(scheme_dir, "WellTogether.xcscheme"), "w").write(scheme)
print("wrote", PROJ)
