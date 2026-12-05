/* desktop wallpaper: load an image with imlib2 and render it into a
   pixmap the size of the screen */

#include <X11/Xlib.h>
#include <Imlib2.h>
#include <stdio.h>
#include <stdlib.h>

enum { FILL, FIT, CENTER, TILE };

/* draw the image into the rectangle x, y, sw, sh of the current drawable */
static void render(int mode, int w, int h, int x, int y, int sw, int sh)
{
	int cw, ch;

	if (mode == FIT) {
		/* whole image, bars of bg on the short sides */
		if ((long)w * sh > (long)h * sw) {
			cw = sw;
			ch = (int)((long)h * sw / w);
		} else {
			ch = sh;
			cw = (int)((long)w * sh / h);
		}
		imlib_render_image_on_drawable_at_size(x + (sw - cw) / 2,
		                                       y + (sh - ch) / 2, cw, ch);
	} else if (mode == CENTER) {
		/* a larger image is cropped to its own monitor */
		imlib_context_set_cliprect(x, y, sw, sh);
		imlib_render_image_on_drawable(x + (sw - w) / 2, y + (sh - h) / 2);
		imlib_context_set_cliprect(0, 0, 0, 0);
	} else {
		/* cover the monitor, cropping the overflow evenly from both sides */
		if ((long)w * sh > (long)h * sw) {
			ch = h;
			cw = (int)((long)h * sw / sh);
		} else {
			cw = w;
			ch = (int)((long)w * sh / sw);
		}
		imlib_render_image_part_on_drawable_at_size((w - cw) / 2,
		                                            (h - ch) / 2, cw, ch,
		                                            x, y, sw, sh);
	}
}

/* returns the pixmap, or 0 when the image cannot be read; fill, fit and
   center show the image on each of the count monitors in mons (x, y,
   width, height each); for TILE the pixmap is the image itself and x
   repeats it across the root */
unsigned long mx_wallpaper(Display *dpy, Window root, Visual *visual,
                           Colormap colormap, int depth, const char *path,
                           int mode, unsigned long bg, int sw, int sh,
                           const int *mons, int count)
{
	char full[4096];
	const char *home = getenv("HOME");
	Imlib_Image img;
	Pixmap pm;
	int w, h, i;

	if (path[0] == '~' && path[1] == '/' && home) {
		snprintf(full, sizeof full, "%s%s", home, path + 1);
		path = full;
	}
	img = imlib_load_image_immediately(path);
	if (!img)
		return 0;
	imlib_context_set_image(img);
	w = imlib_image_get_width();
	h = imlib_image_get_height();

	if (mode == TILE) {
		sw = w;
		sh = h;
	}
	pm = XCreatePixmap(dpy, root, sw, sh, depth);
	if (mode != TILE) {
		/* bars, gaps between monitors and anything off every monitor */
		GC gc = XCreateGC(dpy, pm, 0, NULL);
		XSetForeground(dpy, gc, bg);
		XFillRectangle(dpy, pm, gc, 0, 0, sw, sh);
		XFreeGC(dpy, gc);
	}
	imlib_context_set_display(dpy);
	imlib_context_set_visual(visual);
	imlib_context_set_colormap(colormap);
	imlib_context_set_drawable(pm);
	imlib_context_set_anti_alias(1);

	if (mode == TILE)
		imlib_render_image_on_drawable(0, 0);
	else
		for (i = 0; i < count; i++)
			render(mode, w, h, mons[4 * i], mons[4 * i + 1],
			       mons[4 * i + 2], mons[4 * i + 3]);
	imlib_free_image();
	return pm;
}
