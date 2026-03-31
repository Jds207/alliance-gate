/// Alliance Gate Extension
///
/// A gate extension that supports multi-tribe alliances. Instead of restricting
/// passage to a single tribe, gate owners can build coalitions by allowing multiple
/// tribes through their gates. This creates emergent diplomacy and cooperation
/// mechanics — core to rebuilding civilization in EVE Frontier.
///
/// Features:
/// - Admin configures an alliance of multiple tribes
/// - Characters from ANY allied tribe can receive jump permits
/// - Admin can add/remove tribes from the alliance dynamically
/// - Tracks total permits issued (on-chain activity counter)
/// - Configurable permit expiry duration
module smart_gate_extension::alliance_permit;

use smart_gate_extension::config::{Self, AdminCap, XAuth, ExtensionConfig};
use sui::clock::Clock;
use world::{character::Character, gate::{Self, Gate}};

// === Errors ===
#[error(code = 0)]
const ENotAlliedTribe: vector<u8> = b"Character's tribe is not in the alliance";
#[error(code = 1)]
const ENoAllianceConfig: vector<u8> = b"Missing AllianceConfig on ExtensionConfig";
#[error(code = 2)]
const EExpiryOverflow: vector<u8> = b"Expiry timestamp overflow";
#[error(code = 3)]
const EAllianceEmpty: vector<u8> = b"Alliance must have at least one tribe";
#[error(code = 4)]
const ETribeAlreadyAllied: vector<u8> = b"Tribe is already in the alliance";
#[error(code = 5)]
const ETribeNotFound: vector<u8> = b"Tribe is not in the alliance";

/// Stored as a dynamic field value under `ExtensionConfig`.
public struct AllianceConfig has drop, store {
    /// List of tribe IDs that are allowed through the gate
    allied_tribes: vector<u32>,
    /// How long each jump permit lasts (milliseconds)
    expiry_duration_ms: u64,
    /// Total permits issued through this alliance gate (activity counter)
    total_permits_issued: u64,
}

/// Dynamic-field key for `AllianceConfig`.
public struct AllianceConfigKey has copy, drop, store {}

// === View Functions ===

/// Returns the list of allied tribe IDs.
public fun allied_tribes(extension_config: &ExtensionConfig): vector<u32> {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);
    extension_config.borrow_rule<AllianceConfigKey, AllianceConfig>(AllianceConfigKey {}).allied_tribes
}

/// Returns the permit expiry duration in milliseconds.
public fun expiry_duration_ms(extension_config: &ExtensionConfig): u64 {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);
    extension_config.borrow_rule<AllianceConfigKey, AllianceConfig>(AllianceConfigKey {}).expiry_duration_ms
}

/// Returns the total number of permits issued.
public fun total_permits_issued(extension_config: &ExtensionConfig): u64 {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);
    extension_config.borrow_rule<AllianceConfigKey, AllianceConfig>(AllianceConfigKey {}).total_permits_issued
}

/// Check if a tribe is in the alliance.
fun is_allied(allied_tribes: &vector<u32>, tribe: u32): bool {
    let len = allied_tribes.length();
    let mut i = 0;
    while (i < len) {
        if (*allied_tribes.borrow(i) == tribe) {
            return true
        };
        i = i + 1;
    };
    false
}

/// Find the index of a tribe in the alliance vector. Returns (true, index) or (false, 0).
fun find_tribe_index(allied_tribes: &vector<u32>, tribe: u32): (bool, u64) {
    let len = allied_tribes.length();
    let mut i = 0;
    while (i < len) {
        if (*allied_tribes.borrow(i) == tribe) {
            return (true, i)
        };
        i = i + 1;
    };
    (false, 0)
}

// === Core Logic ===

/// Issue a `JumpPermit` to characters whose tribe is in the alliance.
public fun issue_jump_permit(
    extension_config: &mut ExtensionConfig,
    admin_cap: &AdminCap,
    source_gate: &Gate,
    destination_gate: &Gate,
    character: &Character,
    clock: &Clock,
    ctx: &mut TxContext,
) {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);

    // Read config (immutable borrow first for the check)
    let alliance_cfg = extension_config.borrow_rule<AllianceConfigKey, AllianceConfig>(AllianceConfigKey {});
    let char_tribe = character.tribe();

    // Check if this character's tribe is in the alliance
    assert!(is_allied(&alliance_cfg.allied_tribes, char_tribe), ENotAlliedTribe);

    let expiry_ms = alliance_cfg.expiry_duration_ms;
    let ts = clock.timestamp_ms();
    assert!(ts <= (0xFFFFFFFFFFFFFFFFu64 - expiry_ms), EExpiryOverflow);
    let expires_at_timestamp_ms = ts + expiry_ms;

    // Issue the permit
    gate::issue_jump_permit<XAuth>(
        source_gate,
        destination_gate,
        character,
        config::x_auth(),
        expires_at_timestamp_ms,
        ctx,
    );

    // Increment activity counter (mutable borrow)
    let alliance_cfg_mut = extension_config.borrow_rule_mut<AllianceConfigKey, AllianceConfig>(
        admin_cap,
        AllianceConfigKey {},
    );
    alliance_cfg_mut.total_permits_issued = alliance_cfg_mut.total_permits_issued + 1;
}

// === Admin Functions ===

/// Initialize the alliance with a set of tribes.
public fun set_alliance_config(
    extension_config: &mut ExtensionConfig,
    admin_cap: &AdminCap,
    allied_tribes: vector<u32>,
    expiry_duration_ms: u64,
) {
    assert!(allied_tribes.length() > 0, EAllianceEmpty);
    extension_config.set_rule<AllianceConfigKey, AllianceConfig>(
        admin_cap,
        AllianceConfigKey {},
        AllianceConfig {
            allied_tribes,
            expiry_duration_ms,
            total_permits_issued: 0,
        },
    );
}

/// Add a tribe to the alliance.
public fun add_tribe(
    extension_config: &mut ExtensionConfig,
    admin_cap: &AdminCap,
    tribe: u32,
) {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);
    let alliance_cfg = extension_config.borrow_rule_mut<AllianceConfigKey, AllianceConfig>(
        admin_cap,
        AllianceConfigKey {},
    );
    assert!(!is_allied(&alliance_cfg.allied_tribes, tribe), ETribeAlreadyAllied);
    alliance_cfg.allied_tribes.push_back(tribe);
}

/// Remove a tribe from the alliance.
public fun remove_tribe(
    extension_config: &mut ExtensionConfig,
    admin_cap: &AdminCap,
    tribe: u32,
) {
    assert!(extension_config.has_rule<AllianceConfigKey>(AllianceConfigKey {}), ENoAllianceConfig);
    let alliance_cfg = extension_config.borrow_rule_mut<AllianceConfigKey, AllianceConfig>(
        admin_cap,
        AllianceConfigKey {},
    );
    let (found, index) = find_tribe_index(&alliance_cfg.allied_tribes, tribe);
    assert!(found, ETribeNotFound);
    alliance_cfg.allied_tribes.swap_remove(index);
}
