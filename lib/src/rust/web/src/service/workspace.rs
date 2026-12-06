//! Keeps pages opened from the launcher on the workspace the launcher is shown on.

use std::env;

use remya_launcher_hyprland::{self as hyprland, HyprClient};

use crate::browsers::Family;

#[derive(Debug, PartialEq, Eq)]
pub(super) enum Placement {
    /// A browser window is already here: focus it and open the page as usual.
    Focus(String),
    /// No browser window here: ask the browser for a new window, which opens on this workspace.
    NewWindow,
    /// Open the page as usual and let the browser pick its window.
    Plain,
}

pub(super) fn decide(
    clients: &[HyprClient],
    active_workspace: i64,
    wm_class: Option<&str>,
    desktop_id: &str,
    family: Option<Family>,
) -> Placement {
    // Clients are sorted most recently used first.
    if let Some(window) = hyprland::match_windows(wm_class, desktop_id, clients)
        .into_iter()
        .find(|c| c.workspace_id == active_workspace)
    {
        return Placement::Focus(window.address.clone());
    }
    if family.is_some() {
        Placement::NewWindow
    } else {
        Placement::Plain
    }
}

/// Decides where the page opens and focuses a browser window already on this workspace.
/// Falls back to `Plain` whenever Hyprland is not running or cannot answer.
pub(super) fn place(wm_class: Option<&str>, desktop_id: &str, family: Option<Family>) -> Placement {
    if env::var_os("HYPRLAND_INSTANCE_SIGNATURE").is_none() {
        return Placement::Plain;
    }
    let (Ok(active), Ok(clients)) = (hyprland::active_workspace_id(), hyprland::fetch_clients())
    else {
        return Placement::Plain;
    };
    match decide(&clients, active, wm_class, desktop_id, family) {
        Placement::Focus(address) if hyprland::focus_known_window(&address).is_err() => {
            Placement::Plain
        }
        placement => placement,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn client(address: &str, class: &str, workspace_id: i64) -> HyprClient {
        HyprClient {
            address: address.into(),
            class: class.into(),
            initial_class: class.into(),
            title: String::new(),
            workspace: workspace_id.to_string(),
            workspace_id,
            focus_history_id: None,
        }
    }

    #[test]
    fn focuses_most_recent_browser_window_on_active_workspace() {
        let clients = [
            client("0x1", "firefox", 4),
            client("0x2", "kitty", 2),
            client("0x3", "firefox", 2),
            client("0x4", "firefox", 2),
        ];
        assert_eq!(
            decide(&clients, 2, None, "firefox.desktop", Some(Family::Gecko)),
            Placement::Focus("0x3".into())
        );
    }

    #[test]
    fn matches_startup_wm_class() {
        let clients = [client("0x1", "Chromium-browser", 3)];
        assert_eq!(
            decide(
                &clients,
                3,
                Some("chromium-browser"),
                "org.chromium.Chromium.desktop",
                Some(Family::Chromium)
            ),
            Placement::Focus("0x1".into())
        );
    }

    #[test]
    fn opens_new_window_when_browser_is_elsewhere() {
        let clients = [client("0x1", "google-chrome", 4), client("0x2", "kitty", 2)];
        assert_eq!(
            decide(
                &clients,
                2,
                None,
                "google-chrome.desktop",
                Some(Family::Chromium)
            ),
            Placement::NewWindow
        );
        assert_eq!(
            decide(&[], 2, None, "firefox.desktop", Some(Family::Gecko)),
            Placement::NewWindow
        );
    }

    #[test]
    fn unknown_family_falls_back_to_plain_open() {
        let clients = [client("0x1", "qutebrowser", 4)];
        assert_eq!(
            decide(
                &clients,
                2,
                None,
                "org.qutebrowser.qutebrowser.desktop",
                None
            ),
            Placement::Plain
        );
        assert_eq!(
            decide(&clients, 4, Some("qutebrowser"), "x.desktop", None),
            Placement::Focus("0x1".into())
        );
    }
}
