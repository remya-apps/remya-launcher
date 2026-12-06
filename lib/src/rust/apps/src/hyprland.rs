pub use remya_launcher_hyprland::*;

use crate::protocol::AppWindow;

/// Windows of an application, in the protocol shape the launcher sends to Flutter.
pub fn match_windows(
    startup_wm_class: Option<&str>,
    desktop_id: &str,
    clients: &[HyprClient],
) -> Vec<AppWindow> {
    remya_launcher_hyprland::match_windows(startup_wm_class, desktop_id, clients)
        .into_iter()
        .map(|c| AppWindow {
            id: c.address.clone(),
            title: c.title.clone(),
            workspace: c.workspace.clone(),
        })
        .collect()
}
