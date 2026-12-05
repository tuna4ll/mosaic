IMPLEMENTATION MODULE XServer ;

FROM SYSTEM IMPORT ADR ;
FROM Xlib IMPORT XOpenDisplay, XCloseDisplay, XDefaultScreen, XRootWindow,
                 XDisplayWidth, XDisplayHeight, XDefaultVisual,
                 XDefaultColormap, XDefaultDepth, XPending, XFlush,
                 XConnectionNumber ;
FROM XGlue IMPORT Event, Rect, mx_next_event, mx_install_error_handler,
                  mx_close_im, mx_monitors, mx_watch_monitors ;
FROM Posix IMPORT PollFd, POLLIN, poll ;
FROM libc IMPORT getenv ;
IMPORT Log ;

PROCEDURE Open () : BOOLEAN ;
BEGIN
  dpy := XOpenDisplay (NIL) ;
  IF dpy = NIL
  THEN
    IF getenv (ADR ("DISPLAY")) = NIL
    THEN
      Log.Error ("cannot open display: DISPLAY is not set")
    ELSE
      Log.Error ("cannot open display")
    END ;
    RETURN FALSE
  END ;
  mx_install_error_handler ;
  screen := XDefaultScreen (dpy) ;
  root := XRootWindow (dpy, screen) ;
  width := XDisplayWidth (dpy, screen) ;
  height := XDisplayHeight (dpy, screen) ;
  visual := XDefaultVisual (dpy, screen) ;
  colormap := XDefaultColormap (dpy, screen) ;
  depth := XDefaultDepth (dpy, screen) ;
  UpdateMonitors ;
  RETURN TRUE
END Open ;

PROCEDURE Close ;
BEGIN
  IF dpy # NIL
  THEN
    mx_close_im ;
    IF XCloseDisplay (dpy) = 0 THEN END ;
    dpy := NIL
  END
END Close ;

PROCEDURE WaitEvent (timeoutMs: INTEGER) : BOOLEAN ;
VAR
  pfd: PollFd ;
BEGIN
  IF XPending (dpy) > 0
  THEN
    RETURN TRUE
  END ;
  IF XFlush (dpy) = 0 THEN END ;
  pfd.fd := XConnectionNumber (dpy) ;
  pfd.events := POLLIN ;
  pfd.revents := 0 ;
  IF poll (pfd, 1, timeoutMs) > 0
  THEN
    RETURN XPending (dpy) > 0
  END ;
  RETURN FALSE
END WaitEvent ;

PROCEDURE NextEvent (VAR e: Event) : BOOLEAN ;
BEGIN
  RETURN mx_next_event (dpy, e) # 0
END NextEvent ;

PROCEDURE UpdateMonitors ;
BEGIN
  monitorCount := mx_monitors (dpy, root, monitors, MaxMonitors, primary,
                               width, height)
END UpdateMonitors ;

PROCEDURE WatchMonitors ;
BEGIN
  mx_watch_monitors (dpy, root)
END WatchMonitors ;

(* steps from x, y to the rectangle; 0 inside it *)
PROCEDURE Distance (VAR r: Rect; x, y: INTEGER) : INTEGER ;
VAR
  dx, dy: INTEGER ;
BEGIN
  dx := 0 ;
  dy := 0 ;
  IF x < r.x THEN dx := r.x - x
  ELSIF x >= r.x + r.width THEN dx := x - (r.x + r.width) + 1
  END ;
  IF y < r.y THEN dy := r.y - y
  ELSIF y >= r.y + r.height THEN dy := y - (r.y + r.height) + 1
  END ;
  RETURN dx + dy
END Distance ;

PROCEDURE MonitorAt (x, y: INTEGER) : INTEGER ;
VAR
  i, best, d, bestDistance: INTEGER ;
BEGIN
  best := 0 ;
  bestDistance := Distance (monitors[0], x, y) ;
  FOR i := 1 TO monitorCount - 1 DO
    d := Distance (monitors[i], x, y) ;
    IF d < bestDistance
    THEN
      best := i ;
      bestDistance := d
    END
  END ;
  RETURN best
END MonitorAt ;

PROCEDURE OnScreen (x, y: INTEGER) : BOOLEAN ;
BEGIN
  RETURN Distance (monitors[MonitorAt (x, y)], x, y) = 0
END OnScreen ;

BEGIN
  dpy := NIL ;
  monitorCount := 0 ;
  primary := 0
END XServer.
