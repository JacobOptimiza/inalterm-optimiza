use super::*;
use inal_ui::widgets::kbd_hint;

impl Workspace {
    // Built only while the existing shell picker is visible.
    pub(super) fn compact_commands(&self, cx: &mut Context<Self>) -> AnyElement {
        let p = *Theme::get(cx).palette();
        let mut rows = div().flex().flex_col().p(px(5.));
        type Command = fn(&mut Workspace, &mut Window, &mut Context<Workspace>);
        let actions: [(_, _, _, Command); 5] = [
            (names::SPLIT_RIGHT, t!("Split right"), "split_right", |s, w, c| {
                s.split(SplitDirection::Right, w, c)
            }),
            (names::SPLIT_DOWN, t!("Split down"), "split_down", |s, w, c| {
                s.split(SplitDirection::Down, w, c)
            }),
            (names::SIDEBAR, t!("Toggle file tree"), "toggle_sidebar", |s, w, c| {
                s.toggle_sidebar(w, c)
            }),
            (names::PALETTE, t!("Command palette"), "command_palette", |s, w, c| {
                s.toggle_palette(Mode::Commands, w, c)
            }),
            (names::SETTINGS, t!("Settings"), "open_settings", |s, w, c| s.open_settings(w, c)),
        ];
        for (i, (glyph, label, action_id, run)) in actions.into_iter().enumerate() {
            let shortcut = keys::hint_for(action_id, cx);
            rows = rows.child(
                div()
                    .id(("compact-command", i))
                    .flex()
                    .items_center()
                    .h(px(30.))
                    .px(px(10.))
                    .gap(px(9.))
                    .rounded(px(6.))
                    .cursor_pointer()
                    .hover(|s| s.bg(p.hover))
                    .active(|s| s.bg(p.pressed))
                    .child(icon(glyph, px(14.), p.text_secondary))
                    .child(div().flex_1().min_w_0().truncate().text_sm().child(label))
                    .when_some(shortcut, |d, shortcut| {
                        d.child(div().flex_none().text_color(p.text_tertiary).child(kbd_hint(&shortcut)))
                    })
                    .on_click(cx.listener(move |this, _, w, c| {
                        this.close_menu(c);
                        run(this, w, c);
                    })),
            );
        }
        let terminal = self.active_terminal(cx);
        let term = terminal.as_ref().map(|t| t.read(cx));
        if let Some(path) = term.and_then(|t| t.cwd()) {
            let expanded = self.menu.as_ref().is_some_and(|m| m.folders);
            rows = rows.child(
                div()
                    .id("current-folder")
                    .flex()
                    .items_center()
                    .h(px(30.))
                    .px(px(10.))
                    .gap(px(8.))
                    .text_xs()
                    .text_color(p.text_secondary)
                    .rounded(px(6.))
                    .cursor_pointer()
                    .hover(|s| s.bg(p.hover))
                    .child(icon(IconName::ChevronDown, px(12.), p.text_secondary))
                    .child(div().flex_1().min_w_0().truncate().child(path.display().to_string()))
                    .on_click(cx.listener(|this, _, _, cx| {
                        if let Some(m) = this.menu.as_mut() {
                            m.folders = !m.folders;
                        }
                        cx.notify();
                    })),
            );
            if expanded {
                for (i, dir) in path.ancestors().enumerate() {
                    let target = dir.to_path_buf();
                    rows = rows.child(
                        div()
                            .id(("folder-root", i))
                            .px(px(12.))
                            .py(px(5.))
                            .rounded(px(6.))
                            .text_xs()
                            .truncate()
                            .cursor_pointer()
                            .hover(|s| s.bg(p.hover))
                            .child(dir.display().to_string())
                            .on_click(cx.listener(move |this, _, _, cx| {
                                this.close_menu(cx);
                                if !this.state.sidebar_open {
                                    this.state.sidebar_open = true;
                                    this.tree.update(cx, |tree, cx| tree.set_shown(true, cx));
                                    this.store();
                                }
                                this.tree.update(cx, |tree, cx| tree.set_root(target.clone(), cx));
                                cx.notify();
                            })),
                    );
                }
            }
        }
        rows.child(self.session_info(cx)).into_any_element()
    }
}
impl Workspace {
    fn session_info(&self, cx: &App) -> AnyElement {
        let theme = Theme::get(cx);
        let p = *theme.palette();
        let term = self.active_terminal(cx);
        let t = term.as_ref().map(|t| t.read(cx));
        let shell = t.and_then(|t| t.shell());
        let shell_icon = shell.map(shells::icon_of).unwrap_or(names::TERMINAL);
        let shell_name: SharedString = shell.map(|s| s.name.clone()).unwrap_or_else(|| t!("Terminal").to_string()).into();
        let grid: Option<SharedString> = t.and_then(|t| t.grid_size()).map(|(c, r)| format!("{c}×{r}").into());
        let exited = t.is_some_and(|t| t.exited().is_some());
        let exit_code: Option<i32> = t.and_then(|t| t.last_exit_code());
        let theme_name: SharedString = {
            let n = inal_zed::applied_theme(cx);
            if n.is_empty() { "rustyfiles".into() } else { n }
        };
        let backdrop: SharedString = if self.glass.shown() {
            t!("HyperGlass").into()
        } else if let Some(why) = self.glass.failure() {
            format!("{} · {why}", t!("Mica")).into()
        } else {
            match theme.look.material {
                WindowBackgroundAppearance::MicaBackdrop | WindowBackgroundAppearance::MicaAltBackdrop => t!("Mica").into(),
                WindowBackgroundAppearance::Blurred => t!("Acrylic").into(),
                _ => t!("Solid").into(),
            }
        };
        let dot = || div().size(px(3.)).rounded_full().bg(p.text_tertiary).opacity(0.6);
        div()
            .flex()
            .flex_none()
            .items_center()
            .justify_center()
            .flex_col()
            .py(px(6.))
            .px(px(12.))
            .gap(px(4.))
            .text_size(px(11.))
            .text_color(p.text_tertiary)
            .child(
                div()
                    .flex()
                    .items_center()
                    .gap(px(8.))
                    .min_w_0()
                    .child(
                        div()
                            .flex()
                            .flex_none()
                            .items_center()
                            .gap(px(5.))
                            .text_color(p.text_secondary)
                            .child(icon(shell_icon, px(11.), if exited { p.danger } else { p.accent }))
                            .child(shell_name),
                    )
                    .child(dot())
                    .when_some(grid, |d, g| d.child(g))
                    .when_some(exit_code, |d, code| {
                        let col = if code == 0 { Hsla { h: 145.0 / 360.0, s: 0.55, l: 0.52, a: 1.0 } } else { p.danger };
                        d.child(dot()).child(
                            div()
                                .id("status-exit-code")
                                .px(px(5.))
                                .rounded(px(4.))
                                .bg(Hsla { a: 0.14, ..col })
                                .text_color(col)
                                .child(exit_label(code)),
                        )
                    }),
            )
            .child(
                div()
                    .flex()
                    .flex_none()
                    .items_center()
                    .gap(px(8.))
                    .flex_wrap()
                    .justify_center()
                    .when_some(crate::update::pending_version(), |d, v| {
                        d.child(
                            div()
                                .id("update-ready")
                                .flex()
                                .items_center()
                                .gap(px(5.))
                                .h(px(18.))
                                .px(px(7.))
                                .rounded(px(5.))
                                .bg(Hsla { a: 0.16, ..p.accent })
                                .text_color(p.text)
                                .child(icon(IconName::CircleArrowUp, px(11.), p.accent))
                                // Informative only: updating is a deliberate merge of the official
                                // release into this build, never a click that jumps to it.
                                .child(inal_ui::i18n::fill(t!("Version {version} installed: run Actualizar.ps1"), &[("version", &v)])),
                        )
                        .child(dot())
                    })
                    .child(
                        div()
                            .flex()
                            .items_center()
                            .gap(px(4.))
                            .child(icon(IconName::Palette, px(11.), p.text_tertiary))
                            .child(theme_name),
                    )
                    .child(dot())
                    .child(backdrop)
                    .child(dot())
                    .child(concat!("v", env!("CARGO_PKG_VERSION"))),
            )
            .into_any_element()
    }
}

/// Menu top for a window `vh` tall: below the anchor where it fits, never above the tab row and
/// never panicking on a short window; the panel's max height does the rest.
pub(super) fn menu_y(at_y: f32, vh: f32, est_h: f32, v: f32) -> f32 {
    (at_y + 16.).min((vh - est_h - 8.).max(8.)).max(35.) - (1. - v) * 8.
}

/// The last command's exit code as upstream's status bar worded it, kept in the compact menu.
fn exit_label(code: i32) -> String {
    match code {
        0 => t!("Last command succeeded (exit code 0)").to_string(),
        127 => t!("Last command exit code: 127 (command not found)").to_string(),
        126 => t!("Last command exit code: 126 (permission denied / not executable)").to_string(),
        130 => t!("Last command exit code: 130 (interrupted with Ctrl+C)").to_string(),
        _ => inal_ui::i18n::fill(t!("Last command exit code: {code}"), &[("code", &code.to_string())]),
    }
}

#[cfg(test)]
mod tests {
    use super::{exit_label, menu_y};
    #[test]
    fn exit_labels_cover_upstream_codes() {
        for code in [0, 126, 127, 130, 42] {
            assert!(exit_label(code).contains(&code.to_string()), "{code}");
        }
    }
    #[test]
    fn menu_y_stays_inside_short_windows() {
        // 320px window, tall menu: pinned under the tab row, no panic.
        assert_eq!(menu_y(200., 320., 600., 1.), 35.);
        // Roomy window: just below the anchor.
        assert_eq!(menu_y(100., 900., 400., 1.), 116.);
        // Near the bottom: pulled up so the estimate fits.
        assert_eq!(menu_y(800., 900., 400., 1.), 492.);
    }
}
