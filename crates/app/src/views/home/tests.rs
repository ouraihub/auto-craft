//! Home path selection through the rendered controls and the platform dialog seam.

use gpui_kit::{AppContext as _, TestAppContext, test::TestWindowExt as _};

use super::{HomeView, TargetKind};

#[gpui_kit::test]
fn application_target_can_pick_a_file_inside_a_folder(cx: &mut TestAppContext) {
    let directory = tempfile::tempdir().unwrap();
    let executable = directory.path().join("sample.exe");
    std::fs::write(&executable, []).unwrap();
    let (fixture, home) = crate::testing::open(cx, HomeView::new);
    cx.update(|cx| {
        home.update(cx, |home, cx| {
            home.target_kind = TargetKind::Application;
            cx.notify();
        });
    });
    cx.run_until_parked();

    for (button, path) in [
        ("home-target-folder", directory.path()),
        ("home-target-file", executable.as_path()),
    ] {
        cx.update_window(fixture.window, |_, window, cx| {
            window.render_frame(cx);
            window.click(button, cx);
        })
        .unwrap();
        assert!(cx.did_prompt_for_paths());
        cx.simulate_path_prompt_response(|options| {
            let selectable = (options.files && !options.directories && path.is_file())
                || (options.directories && path.is_dir());
            let expected_prompt = if path.is_file() {
                rust_i18n::t!("app.home.choose_file").into_owned()
            } else {
                rust_i18n::t!("app.home.choose_folder").into_owned()
            };
            assert_eq!(options.prompt.as_deref(), Some(expected_prompt.as_str()));
            selectable.then(|| vec![path.to_path_buf()])
        });
        cx.run_until_parked();
        cx.update_window(fixture.window, |_, window, cx| {
            window.render_frame(cx);
            assert_eq!(
                home.read(cx).target.read(cx).value().as_str(),
                path.to_str().unwrap(),
            );
        })
        .unwrap();
    }
}
