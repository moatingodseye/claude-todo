# Removes the todo hooks from Claude Code's settings, and nothing else.
#
# Run unhook.cmd rather than this directly - it sets the execution policy for you.
#
# By default it scrubs both scopes, whichever exist:
#     this project   <the folder you run it from>\.claude\settings.json
#     global         %USERPROFILE%\.claude\settings.json
#
# It removes only the individual hook ENTRIES whose command runs todo.exe or the viewer. It does not
# remove a whole SessionStart or Stop section, because you may well have hooks of your own in there
# and taking them out with ours would be worse than the problem you are trying to fix.
#
# `-Scope` narrows it, and exists because `install.ps1 -Global` does. Once the hooks can be wired
# globally, "take them out of THIS project" and "take them out everywhere" are different requests,
# and until 2026-08-28 this script could only do the second - so unwiring one repo silently unwired
# every repo. **`both` stays the default and a bare invocation is unchanged**, because the bare
# invocation is the panic button and a panic button that has become narrower is worse than one that
# was always blunt.

param(
    # Which project to scrub. The deployment copy is run from the project folder, so the default is
    # right there; the source repo's wrapper passes its own folder, because the repo root IS the
    # project.
    [string]$Project = '',
    # both   - this project AND global. The default, and what a bare run has always done.
    # project- only the project named by -Project, or the folder you are in. Leaves global alone.
    # global - only %USERPROFILE%\.claude\settings.json. Leaves every project alone.
    [ValidateSet('both', 'project', 'global')]
    [string]$Scope = 'both'
)

$ErrorActionPreference = 'Stop'

# Anything that runs one of our binaries, or one of the two launchers that USED to start the viewer for
# the SessionStart hook: `todoui-start.cmd` as shipped, `tool\showview.ps1` in this repo. Both are
# retired - `todo-startup.exe` has owned starting things since 1.2.0, and `showview.ps1` was deleted
# from this repo on 2026-08-31 (`#288`) because a second program that starts a viewer bypasses the
# launcher's mutex and its one-window guard. **Their names stay in $ours regardless**, for exactly the
# reason the retired binary names below stay: this scrubber's job is to remove hooks somebody installed
# EARLIER, and a machine wired by an older release still has one of these in its settings.
#
# Deliberately specific: a hook of yours that merely mentions the word "todo" is none of our business.
#
# The launchers have to be listed by name, because neither runs `todoui.exe` in its own command line -
# it is named inside the script. Without them this scrubber reported success while leaving the viewer
# hook in place, and the viewer hook is the one that hangs Claude Code on a cold start. Found at work
# on 2026-08-19 against the shipped launcher; `showview.ps1` had the identical hole here.
# See plan\2026-08-19-cli-papercuts.md, item 3.
# The v1 binaries are listed too, and NOT by widening `todo\.exe` to `todo.*\.exe`. Neither
# `todocli.exe` nor `todoserver.exe` nor `todo-rs.exe` contains the string "todo.exe", so a hook
# pointed at the v1 sandbox would have survived this scrubber untouched - the identical hole the
# shipped launcher had, in a new place, and on the hook that DENIES tool calls. A hook you cannot
# remove is the one you most need to be able to remove.
#
# Spelled out rather than pattern-matched so it stays "deliberately specific": a hook of RB's that
# merely mentions the word "todo" is still none of our business.
#
# The todo-xyz names were added on 2026-08-25 and the OLD ones were kept. A retired name is never
# removed from this list, because this scrubber's whole job is to remove hooks somebody installed
# EARLIER - dropping `todo-rs.exe` the day it became `todo-cli.exe` would leave every hook the previous
# release wrote pointing at a binary that is gone, which is exactly the hole described above in a third
# new place. Kept identical to $ours in install.ps1.
$ours = 'todo\.exe|todocli\.exe|todoserver\.exe|todo-rs\.exe|todoui\.exe|todo-cli\.exe|todo-server\.exe|todo-ui\.exe|todo-startup\.exe|todo-web\.exe|todoui-once|todoui-start|showview'

function Scrub([string]$path, [string]$scope) {
    Write-Host ''
    Write-Host "[$scope] $path"
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Host '  not present - nothing to undo.'
        return $true
    }

    try {
        $json = [System.IO.File]::ReadAllText($path) | ConvertFrom-Json
    } catch {
        Write-Host "  this file does not parse as JSON, so it was not touched: $($_.Exception.Message)"
        return $false
    }

    $removed = 0

    # The todo-compact mod, which `install.ps1` loads through this variable since 1.2.38 - `#647`. Only
    # when it names a todo-compact folder: anyone else's list of mods is theirs.
    $mods = if ($json.env) { [string]$json.env.CLAUDE_CODE_PLUGIN_DIRS } else { '' }
    if ($mods -and ($mods.TrimEnd('\', '/') -match '[\\/]todo-compact$')) {
        $json.env.PSObject.Properties.Remove('CLAUDE_CODE_PLUGIN_DIRS')
        Write-Host "  removed CLAUDE_CODE_PLUGIN_DIRS: $mods"
        $removed++
    }

    # No hooks section skips every event below - `$null`'s properties are `$null` - and the env change,
    # if any, is still written.

    # Every event this tool installs a hook into. PreToolUse added 2026-08-21 with the gate that
    # denies edits while a capture is untriaged - and it is the MOST important one to be able to
    # remove, because a hook that refuses tool calls is a hook that can stop you fixing it. Leaving
    # it off this list would have been the same hole as the viewer launcher: an escape hatch
    # reporting success while the thing you needed removing stayed put.
    # SessionEnd and PostToolUse added 2026-10-11 (#538), when install.ps1 started wiring them.
    # PermissionRequest added with #846.
    foreach ($event in @('SessionStart', 'UserPromptSubmit', 'PreToolUse', 'Stop', 'SessionEnd', 'PostToolUse', 'PermissionRequest')) {
        if ($json.hooks.PSObject.Properties.Name -notcontains $event) { continue }

        $keptgroups = @()
        foreach ($group in @($json.hooks.$event)) {
            $keep = @()
            foreach ($hook in @($group.hooks)) {
                if ($hook.command -and ($hook.command -match $ours)) {
                    Write-Host "  removed from ${event}: $($hook.command)"
                    $removed++
                } else {
                    $keep += $hook
                }
            }
            # A group with nothing left in it goes; a group with your hooks still in it stays.
            if ($keep.Count -gt 0) {
                $group.hooks = $keep
                $keptgroups += $group
            }
        }
        if ($keptgroups.Count -gt 0) {
            $json.hooks.$event = $keptgroups
        } else {
            $json.hooks.PSObject.Properties.Remove($event)
        }
    }

    if ($removed -eq 0) {
        Write-Host '  none of our hooks, nor our mod, present - left untouched.'
        return $true
    }

    # Written without a BOM, and read straight back: a settings file that no longer parses would
    # silently disable every setting in it, which is a worse outcome than the hooks staying put.
    $out = $json | ConvertTo-Json -Depth 100
    [System.IO.File]::WriteAllText($path, $out, (New-Object System.Text.UTF8Encoding($false)))
    try {
        [void]([System.IO.File]::ReadAllText($path) | ConvertFrom-Json)
    } catch {
        Write-Host '  REWRITTEN FILE DOES NOT PARSE. Open it and remove the todo entries by hand.'
        return $false
    }
    Write-Host "  removed $removed entr$(if ($removed -eq 1) { 'y' } else { 'ies' }), and the file still parses."
    return $true
}

$ok = $true
if ($env:TODOSETTINGS) {
    # One specific file, for testing this script.
    if (-not (Scrub $env:TODOSETTINGS 'named by TODOSETTINGS')) { $ok = $false }
} else {
    if ($Scope -ne 'global') {
        $where = if ($Project) { $Project } else { (Get-Location).Path }
        if (-not (Scrub (Join-Path $where '.claude\settings.json') 'this project')) { $ok = $false }
    }
    if ($Scope -ne 'project') {
        # The same expression `install.ps1 -Global` writes to. The two must name the identical file
        # or the escape hatch scrubs somewhere the installer never wrote.
        if (-not (Scrub (Join-Path $env:USERPROFILE '.claude\settings.json') 'global')) { $ok = $false }
    }
}

Write-Host ''
if ($ok) {
    Write-Host 'Done. Start Claude Code again.'
    exit 0
}
Write-Host 'ONE OR MORE FILES COULD NOT BE FIXED - see above.'
exit 1
