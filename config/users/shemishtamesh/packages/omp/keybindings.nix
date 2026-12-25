{
  "app.transcript.search" = "ctrl+/";
  "app.transcript.lineUp" = "alt+u";
  "app.transcript.lineDown" = "alt+d";
  "app.transcript.top" = [
    "ctrl+home"
    "alt+ctrl+b"
  ];
  "app.transcript.bottom" = [
    "ctrl+end"
    "alt+ctrl+e"
  ];
  "app.transcript.pageUp" = [
    "pageUp"
    "alt+ctrl+u"
  ];
  "app.transcript.pageDown" = [
    "pageDown"
    "alt+ctrl+d"
  ];
  "tui.select.pageUp" = [
    "pageUp"
    "alt+ctrl+u"
  ];
  "tui.select.pageDown" = [
    "pageDown"
    "alt+ctrl+d"
  ];
  "tui.select.confirm" = [
    "enter"
    "ctrl+y"
  ];
  # Command completion uses input.submit rather than select.confirm.
  "tui.input.submit" = [
    "enter"
    "ctrl+y"
  ];
  "tui.editor.yank" = [ ];
  "tui.select.up" = [
    "up"
    "ctrl+k"
    "ctrl+p"
  ];
  "tui.select.down" = [
    "down"
    "ctrl+j"
    "ctrl+n"
  ];
  "tui.editor.cursorUp" = [
    "up"
    "ctrl+k"
  ];
  "tui.editor.cursorDown" = [
    "down"
    "ctrl+j"
  ];
  "tui.editor.cursorLeft" = [
    "left"
    "ctrl+h"
  ];
  "tui.editor.cursorRight" = [
    "right"
    "ctrl+l"
  ];

  # OMP does not automatically remove defaults claimed by cursor remaps.
  "tui.input.newLine" = "shift+enter";
  "tui.editor.deleteToLineEnd" = [ ];
  # Keep Ctrl+L for cursorRight; live voice remains available through /live.
  "app.live.toggle" = [ ];

  # App shortcuts run before completion menus; reserve Ctrl+P for selection.
  "app.model.cycleForward" = "ctrl+alt+p";
  "app.model.cycleBackward" = "ctrl+alt+shift+p";
  "app.session.togglePath" = "ctrl+alt+p";

  "app.editor.external" = "ctrl+g";
}
