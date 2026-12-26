// the demo draws itself (into the application surface, so -shots can save it); the self-test shows the demo while it
// presses its buttons
if (variable_global_exists("demo") && is_struct(global.demo)) demo_draw();
else draw_clear(#1d2430);
