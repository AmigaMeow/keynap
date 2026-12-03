//! Non-Windows development stub (allows `cargo check` / `cargo test` on macOS & Linux
//! while Linux `evdev` EVIOCGRAB backend is added next).

use super::BlockerShared;
use std::sync::atomic::Ordering;
use std::sync::Arc;

pub struct StubHookController {
    shared: Arc<BlockerShared>,
}

impl StubHookController {
    pub fn new(shared: Arc<BlockerShared>) -> Self {
        Self { shared }
    }

    pub fn start(&self) -> Result<(), String> {
        self.shared.active.store(true, Ordering::SeqCst);
        Ok(())
    }

    pub fn stop(&self) {
        self.shared.active.store(false, Ordering::SeqCst);
    }
}
