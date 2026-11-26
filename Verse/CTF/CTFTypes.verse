using { /UnrealEngine.com/Temporary/Diagnostics }

# -------------------------------------------------------------------------------------
# CTF Types & Shared Contracts
#
# This file declares the data types shared by every Verse file in the CTF sample.
# Because Verse compiles a project as a whole, a type declared here is visible to
# every other file in `Verse/CTF/` without an explicit import.
# -------------------------------------------------------------------------------------

# The lifecycle of a team's flag, as described in docs/CaptureTheFlag.md.
flag_state<public> := enum:
    # Sitting on the home base; the opposing team can pick it up.
    Available
    # Being carried by a member of the opposing team (not yet captured).
    PickedUp
    # Dropped on the ground by a carrier; must be returned to its base.
    Dropped
    # Returned to base with a score awarded; play continues.
    Captured

# A dedicated log channel so CTF output is easy to filter in the editor log.
# Every service builds its `log` from this channel.
ctf_log_channel<public> := class(log_channel){}

# A helper that turns a plain string into a localizable `message`.
# `hud_message_device.Show` expects a `message`, and string interpolation inside
# a message literal is how Verse renders dynamic text. The `<localizes>`
# attribute is what the localization pipeline looks for.
StringToMessage<localizes>(S:string):message = "{S}"