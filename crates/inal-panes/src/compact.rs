//! Compact caption for the top-right live pane. Keep native controls and tab hit testing separate.
use super::*;
use gpui_kit::component::TitleBar;
use tree::Node;

// Three native 34px buttons and a permanent drag target when tabs overflow.
const CAPTION: f32 = 152.0;

fn corner(node: &Node) -> Option<PaneId> {
    match node {
        Node::Leaf(id) => Some(*id),
        Node::Split(split) => {
            let mut live = split.children.iter().filter(|c| !c.closing);
            let edge = if split.axis == Axis::Horizontal {
                live.next_back()
            } else {
                live.next()
            };
            edge.and_then(|c| corner(&c.node))
        }
    }
}

pub(super) fn owns_caption(tree: &Tree, zoomed: Option<PaneId>, id: PaneId) -> bool {
    zoomed.or_else(|| corner(&tree.root)) == Some(id)
}

pub(super) fn reserved(width: f32, owner: bool) -> f32 {
    if !owner {
        return 0.;
    }
    // A very narrow split needs its own row for controls to keep + and the menu accessible.
    if width < CAPTION + 128. { 0. } else { CAPTION }
}

pub(super) fn row(bar: AnyElement, width: f32, bg: Hsla) -> AnyElement {
    div()
        .flex()
        .flex_none()
        .w_full()
        .bg(bg)
        .when(width == 0., |d| d.flex_col_reverse())
        .child(div().flex_1().min_w_0().when(width == 0., |d| d.flex_none().w_full()).child(bar))
        .child(
            div()
                .flex_none()
                .when(width > 0., |d| d.w(px(width)))
                .when(width == 0., |d| d.w_full())
                .child(TitleBar::new().bg(bg).border_color(Hsla { a: 0., ..bg })),
        )
        .into_any_element()
}

#[cfg(test)]
mod tests {
    use super::{CAPTION, PaneId, Tree, owns_caption, reserved};
    use crate::SplitDirection;
    #[test]
    fn caption_tracks_splits_zoom_and_closing() {
        let (a, b, c) = (PaneId(1), PaneId(2), PaneId(3));
        let mut tree = Tree::new(a);
        assert!(tree.split(a, b, SplitDirection::Right, 0., false));
        assert!(tree.split(b, c, SplitDirection::Down, 0., false));
        assert!(owns_caption(&tree, None, b));
        assert!(owns_caption(&tree, Some(c), c));
        assert!(!owns_caption(&tree, Some(c), b));
        tree.remove(b, 1., true);
        assert!(owns_caption(&tree, None, c));
        assert_eq!(reserved(180., true), 0.);
        assert_eq!(reserved(CAPTION + 127., true), 0.);
        assert_eq!(reserved(CAPTION + 128., true), CAPTION);
        assert_eq!(reserved(900., true), CAPTION);
        assert_eq!(reserved(900., false), 0.);
    }
}
