import re
import weakref
from aqt import dialogs, gui_hooks, mw
from aqt.qt import QCursor, QInputDialog, QMenu, QMessageBox, Qt, QTimer

FIELD_MENUS = {
    "Part of Speech": {
        "button": "POS ▾",
        "tip": "Insert Part of Speech",
        "append": False,
        "items": [
            "noun",
            "verb",
            "adj.",
            "adv.",
            "pron.",
            "part.",
            "indecl.",
            "phrase",
        ],
    },
    "Grammar": {
        "button": "Gram ▾",
        "tip": "Toggle Grammar / Inflection",
        "append": True,
        "items": {
            "Pāli": [
                "masc. a-stem",
                "neut. a-stem",
                "fem. ā-stem",
                "masc./neut. i-stem",
                "fem. i/ī-stem",
                "masc./neut. u-stem",
                "cl. 1 (bhū)",
                "cl. 2 (rudh)",
                "cl. 3 (div)",
                "cl. 4 (su)",
                "cl. 5 (kī)",
                "cl. 6 (tan)",
                "cl. 7 (cur)",
                "caus.",
                "pp.",
                "ger.",
            ],
            "Sinhala": [
                "anim. masc.",
                "anim. fem.",
                "inan.",
                "class I (balanavā)",
                "class II (kapavanavā)",
                "class III (naṭanavā)",
                "involitive",
                "verbal noun",
            ],
        },
    },
}

_editors = weakref.WeakSet()

class MultiSelectMenu(QMenu):
    def mouseReleaseEvent(self, event):
        action = self.activeAction()
        if action is not None and action.isCheckable() and action.isEnabled():
            action.trigger()
            return
        super().mouseReleaseEvent(event)

    def keyPressEvent(self, event):
        action = self.activeAction()
        if (
            action is not None
            and action.isCheckable()
            and action.isEnabled()
            and event.key() in (Qt.Key.Key_Return, Qt.Key.Key_Enter, Qt.Key.Key_Space)
        ):
            action.trigger()
            return
        super().keyPressEvent(event)

def _strip_html(text):
    return re.sub(r"<[^>]+>", "", text).strip()

def _parse_existing(text):
    clean = _strip_html(text)
    return [part.strip() for part in clean.split(",") if part.strip()]

def _note_headword(note):
    for field_name in ("Romanisation", "Script"):
        if field_name in note and _strip_html(note[field_name]):
            return _strip_html(note[field_name])
    for val in note.values():
        clean = _strip_html(val)
        if clean:
            return clean
    return str(note.id)

def _populate_menu(menu, editor, field_name, items, multi, existing):
    if isinstance(items, dict):
        for submenu_title, subitems in items.items():
            sub = MultiSelectMenu(submenu_title, menu) if multi else QMenu(submenu_title, menu)
            menu.addMenu(sub)
            _populate_menu(sub, editor, field_name, subitems, multi, existing)
    else:
        for label in items:
            action = menu.addAction(label)
            if multi:
                action.setCheckable(True)
                action.setChecked(label in existing)
                action.toggled.connect(
                    lambda checked, f=field_name, val=label: toggle_field_value(
                        editor, f, val, checked
                    )
                )
            else:
                action.triggered.connect(
                    lambda checked=False, f=field_name, val=label: set_field_value(editor, f, val)
                )

def show_field_menu(editor, field_name):
    if not editor.note or field_name not in editor.note or field_name not in FIELD_MENUS:
        return
    cfg = FIELD_MENUS[field_name]
    multi = bool(cfg.get("append"))
    existing = _parse_existing(editor.note[field_name]) if multi else []

    menu = MultiSelectMenu(editor.widget) if multi else QMenu(editor.widget)
    _populate_menu(menu, editor, field_name, cfg["items"], multi, existing)

    if multi and existing:
        menu.addSeparator()
        clear_action = menu.addAction("Clear")
        clear_action.triggered.connect(
            lambda checked=False, f=field_name: clear_field_value(editor, f)
        )

    menu.exec(QCursor.pos())

def set_field_value(editor, field_name, value):
    if not editor.note or field_name not in editor.note:
        return
    editor.note[field_name] = value
    editor.loadNoteKeepingFocus()

def toggle_field_value(editor, field_name, value, checked):
    if not editor.note or field_name not in editor.note:
        return
    existing = _parse_existing(editor.note[field_name])
    if checked and value not in existing:
        existing.append(value)
    elif not checked and value in existing:
        existing.remove(value)
    editor.note[field_name] = ", ".join(existing)
    editor.loadNoteKeepingFocus()

def clear_field_value(editor, field_name):
    if not editor.note or field_name not in editor.note:
        return
    editor.note[field_name] = ""
    editor.loadNoteKeepingFocus()

def _pick_target_note(parent_widget, exclude_nid):
    query, ok = QInputDialog.getText(
        parent_widget,
        "Insert Reciprocal Note Link",
        "Search target note (e.g., gilānapaccaya or gilanpasa):",
    )
    if not ok or not query.strip():
        return None

    nids = [nid for nid in mw.col.find_notes(query.strip()) if nid != exclude_nid]
    if not nids:
        QMessageBox.information(parent_widget, "No Matches", "No matching notes found.")
        return None

    choices = []
    notes_by_label = {}
    for nid in nids[:25]:
        note = mw.col.get_note(nid)
        preview = " · ".join(_strip_html(v) for v in list(note.values())[:3] if _strip_html(v))
        label = f"{preview} [nid:{nid}]" if preview else f"[nid:{nid}]"
        choices.append(label)
        notes_by_label[label] = note

    chosen, ok = QInputDialog.getItem(
        parent_widget,
        "Select Target Note",
        "Matching notes:",
        choices,
        0,
        False,
    )
    if not ok or chosen not in notes_by_label:
        return None
    return notes_by_label[chosen]

def _apply_reciprocal_link(source_note, target_note, active_field=None, editor=None):
    forward_token = f"[nid:{target_note.id}|{_note_headword(target_note)}]"
    back_token = f"[nid:{source_note.id}|{_note_headword(source_note)}]"

    default_field = (
        "Related"
        if "Related" in source_note
        else ("Morphology" if "Morphology" in source_note else next(iter(source_note.keys()), None))
    )
    forward_field = (
        active_field
        if active_field and active_field in source_note
        else default_field
    )
    if forward_field and f"[nid:{target_note.id}" not in source_note[forward_field]:
        existing = source_note[forward_field].strip()
        source_note[forward_field] = f"{existing} {forward_token}".strip()
        if editor is not None and editor.note is source_note:
            editor.loadNoteKeepingFocus()
        else:
            mw.col.update_note(source_note)

    back_field = (
        "Related"
        if "Related" in target_note
        else ("Morphology" if "Morphology" in target_note else next(iter(target_note.keys()), None))
    )
    if back_field and f"[nid:{source_note.id}" not in target_note[back_field]:
        back_existing = target_note[back_field].strip()
        target_note[back_field] = f"{back_existing} {back_token}".strip()
        mw.col.update_note(target_note)

def insert_note_link(editor):
    if not editor.note or not mw.col:
        return

    active_field = None
    if editor.currentField is not None:
        fields = list(editor.note.keys())
        if 0 <= editor.currentField < len(fields):
            active_field = fields[editor.currentField]

    # Case 1: Editing an existing note (Browser, Edit Current, or already-saved Add note)
    if editor.note.id:
        target_note = _pick_target_note(editor.widget, editor.note.id)
        if target_note:
            _apply_reciprocal_link(editor.note, target_note, active_field, editor=editor)
        return

    # Case 2: Inside the Add dialog (note not yet saved, so nid == 0)
    if not any(_strip_html(v) for v in editor.note.values()):
        QMessageBox.information(
            editor.widget,
            "Empty Note",
            "Fill in at least one field before saving and linking this note.",
        )
        return

    target_note = _pick_target_note(editor.widget, 0)
    if not target_note:
        return

    def _save_in_place():
        deck_id = (
            editor.parentWindow.deck_chooser.selected_deck_id
            if hasattr(editor.parentWindow, "deck_chooser")
            else mw.col.decks.current()["id"]
        )
        mw.col.add_note(editor.note, deck_id)
        editor.addMode = False
        if hasattr(editor.parentWindow, "form") and hasattr(editor.parentWindow.form, "buttonBox"):
            add_btn = editor.parentWindow.form.buttonBox.button(
                editor.parentWindow.form.buttonBox.StandardButton.Ok
            )
            if add_btn:
                add_btn.setText("Close")
                add_btn.clicked.disconnect()
     
        _apply_reciprocal_link(editor.note, target_note, active_field, editor=editor)

    editor.call_after_note_saved(_save_in_place)

def on_webview_cmd(handled, message, context):
    if message.startswith("open_nid:"):
        nid_str = message.split(":", 1)[1]
        if nid_str.isdigit():
            browser = dialogs.open("Browser", mw)
            browser.search_for(f"nid:{nid_str}")
        return (True, None)
    return handled

def on_editor_init(buttons, editor):
    _editors.add(editor)
    for field_name, cfg in FIELD_MENUS.items():
        btn = editor.addButton(
            icon=None,
            cmd=f"dropdown_{field_name.lower().replace(' ', '_')}",
            func=lambda ed, f=field_name: show_field_menu(ed, f),
            tip=cfg["tip"],
            label=cfg["button"],
        )
        buttons.append(btn)

    link_btn = editor.addButton(
        icon=None,
        cmd="insert_nid_link",
        func=insert_note_link,
        tip="Search and insert reciprocal [nid:...] link between two notes",
        label="Link ▾",
    )
    buttons.append(link_btn)

def on_focus_field(note, field_idx):
    field_names = list(note.keys())
    if field_idx >= len(field_names):
        return
    field_name = field_names[field_idx]
    if field_name not in FIELD_MENUS:
        return
    if _strip_html(note[field_name]):
        return

    for editor in list(_editors):
        if editor.note is note:
            QTimer.singleShot(0, lambda ed=editor, f=field_name: show_field_menu(ed, f))
            break

gui_hooks.editor_did_init_buttons.append(on_editor_init)
gui_hooks.editor_did_focus_field.append(on_focus_field)
gui_hooks.webview_did_receive_js_message.append(on_webview_cmd)
