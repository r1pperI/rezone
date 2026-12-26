//! The names of the program, all in one place.

/// The name people see.
pub const NAME: &str = "RE:ZONE";
/// The line below the name.
pub const BY: &str = "by Motter Company";
/// The folder with the settings, below the system's folder for them. It keeps the working name of
/// the program, so that nobody has to sign in or pair Soloist again.
pub const DATA_DIR: &str = "motter-player";
/// The name where a colon is not allowed: files, shortcuts, the registry.
pub const FILE_NAME: &str = "REZONE";
/// `owner/project` on GitHub. The updater is off as long as there is none.
pub const PROJECT: Option<&str> = Some("r1pperI/rezone");
/// The application of the project's owner in the Discord Developer Portal.
pub const DISCORD_CLIENT_ID: Option<&str> = None;
pub const VERSION: &str = env!("CARGO_PKG_VERSION");
