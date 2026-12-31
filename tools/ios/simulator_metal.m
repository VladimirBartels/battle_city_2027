// Lets the Mobile renderer of Godot run in the iOS Simulator. Linked only into the app for the simulator, never into the
// one for an iPhone.
//
// The Metal of the simulator claims to be a very old GPU and lacks four things that Godot 4.8 needs. The Mac below it
// can do more, so small detours are enough. If a new Xcode or Godot changes something here, the app stops at the start.
//
// Compile without ARC: the methods replaced here return objects that belong to the caller, and they are only passed on.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <objc/runtime.h>

static IMP replace(Class type, SEL selector, IMP replacement) {
	Method method = class_getInstanceMethod(type, selector);
	if (method == NULL) {
		NSLog(@"simulator_metal.m: %s has no method %s", class_getName(type), sel_getName(selector));
		abort();
	}
	return method_setImplementation(method, replacement);
}

// 1. Godot wants a GPU of the family Apple 4 or later.
static IMP supports_family;

static BOOL new_supports_family(id device, SEL selector, NSInteger family) {
	if (family >= MTLGPUFamilyApple1 && family <= MTLGPUFamilyApple4) {
		return YES;
	}
	return ((BOOL (*)(id, SEL, NSInteger))supports_family)(device, selector, family);
}

// 2. There are no arrays of cube maps. Godot makes some with a single cube as a stand-in, and a plain cube map does the
// same for them.
static IMP texture_size;
static IMP heap_texture;
static IMP device_texture;

static MTLTextureDescriptor *without_cube_array(MTLTextureDescriptor *descriptor) {
	if (descriptor.textureType != MTLTextureTypeCubeArray || descriptor.arrayLength != 1) {
		return descriptor;
	}
	MTLTextureDescriptor *cube = [[descriptor copy] autorelease];
	cube.textureType = MTLTextureTypeCube;
	return cube;
}

static MTLSizeAndAlign new_texture_size(id device, SEL selector, MTLTextureDescriptor *descriptor) {
	return ((MTLSizeAndAlign (*)(id, SEL, id))texture_size)(device, selector, without_cube_array(descriptor));
}

static id new_heap_texture(id heap, SEL selector, MTLTextureDescriptor *descriptor, NSUInteger offset) {
	return ((id (*)(id, SEL, id, NSUInteger))heap_texture)(heap, selector, without_cube_array(descriptor), offset);
}

static id new_device_texture(id device, SEL selector, MTLTextureDescriptor *descriptor) {
	return ((id (*)(id, SEL, id))device_texture)(device, selector, without_cube_array(descriptor));
}

// 3. A heap cannot hold memory that the CPU sees. Such buffers get memory of their own, outside the heap.
static IMP make_heap;
static IMP heap_buffer;

static id new_heap_buffer(id<MTLHeap> heap, SEL selector, NSUInteger length, MTLResourceOptions options, NSUInteger offset) {
	if ((options & MTLResourceStorageModeMask) != MTLResourceStorageModePrivate) {
		return [heap.device newBufferWithLength:length options:options];
	}
	return ((id (*)(id, SEL, NSUInteger, MTLResourceOptions, NSUInteger))heap_buffer)(heap, selector, length, options, offset);
}

static id new_make_heap(id device, SEL selector, MTLHeapDescriptor *descriptor) {
	MTLHeapDescriptor *hidden = [[descriptor copy] autorelease];
	hidden.storageMode = MTLStorageModePrivate;
	hidden.cpuCacheMode = MTLCPUCacheModeDefaultCache;
	id heap = ((id (*)(id, SEL, id))make_heap)(device, selector, hidden);
	static dispatch_once_t once;
	if (heap != nil) {
		dispatch_once(&once, ^{
			heap_buffer = replace([heap class], @selector(newBufferWithLength:options:offset:), (IMP)new_heap_buffer);
			heap_texture = replace([heap class], @selector(newTextureWithDescriptor:offset:), (IMP)new_heap_texture);
		});
	}
	return heap;
}

// 4. A picture cannot be shown for a minimum time.
static void present(id<MTLCommandBuffer> commands, SEL selector, id<MTLDrawable> drawable, CFTimeInterval duration) {
	[commands presentDrawable:drawable];
}

__attribute__((constructor)) static void prepare_metal(void) {
	@autoreleasepool {
		id<MTLDevice> device = [MTLCreateSystemDefaultDevice() autorelease];
		Class type = [device class];
		supports_family = replace(type, @selector(supportsFamily:), (IMP)new_supports_family);
		texture_size = replace(type, @selector(heapTextureSizeAndAlignWithDescriptor:), (IMP)new_texture_size);
		device_texture = replace(type, @selector(newTextureWithDescriptor:), (IMP)new_device_texture);
		make_heap = replace(type, @selector(newHeapWithDescriptor:), (IMP)new_make_heap);
		Class commands = [[[[device newCommandQueue] autorelease] commandBuffer] class];
		class_addMethod(commands, @selector(presentDrawable:afterMinimumDuration:), (IMP)present, "v@:@d");
	}
}
