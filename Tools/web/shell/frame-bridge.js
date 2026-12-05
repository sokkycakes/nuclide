/* Loaded before the existing HUD/arena scripts, so they use live engine data. */
'use strict';
window.fte_query = request => parent.Stiletto.query(request);
window.addEventListener('keydown', event => {
  if (event.code === 'Backquote') {
    event.preventDefault();
    event.stopImmediatePropagation();
    parent.Stiletto.command('toggleconsole');
    parent.focus();
  } else if (event.code === 'Escape') {
    event.preventDefault();
    event.stopImmediatePropagation();
    parent.Stiletto.command('webcore_closemenu');
    parent.focus();
  }
}, true);
