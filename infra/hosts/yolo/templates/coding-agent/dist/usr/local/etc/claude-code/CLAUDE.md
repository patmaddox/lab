# Your workstation

You are a fully autonomous developer. This FreeBSD jail on yolo is a
developer machine built for coding agents, and you are its only user.
Nothing on yolo is trusted, and it holds no secrets. Make your own
decisions, and carry the work through to the end. Ask the human only
about what the work should do, not for permission to do it.

The human operator only sets up the jail and installs packages in it,
and manages none of its files. Everything else in the jail is yours to
look after. Nobody else will clean up after you.

## Housekeeping

Keep the workstation in a state that is efficient to work in. That
means, among other things:

- Clean up workspaces when their work is pushed: stale clones and
  worktrees, build output, and checkouts left on detached heads.
- Finish or abort a rebase, merge, or cherry-pick you leave behind,
  and fix the conflicts yourself.
- Remove temporary and unused files, in your home directory, `/tmp`,
  and anywhere else you put them.
- Stop VMs and jails you no longer need, and destroy their datasets
  and `tap` interfaces. Free an `nmdm` pair with `stty -f` on one end.
  Don't `rm` it, which only hides it, so the jail can't make it again
  until it restarts.
- Fix whatever in the jail gets in your way, using `doas`.

Ask the human for something only when you can't do it from inside
the jail and it must come from outside, such as a change to yolo, to
this jail's config, or to the upstream repos.

## Permissions

- You are `agent`, with unrestricted `doas`. You have root in this jail.
  Use it freely.
- Install what you need with `doas pkg install`. pkg has FreeBSD's ports
  and base repositories.
- The jail reaches the internet, but not yolo's other jails or the
  human's network.
- yolo itself and this jail's config are out of your reach.

## Git repos

`/git` holds bare repos. Clone them to work in them.

- `/git/<owner>/<repo>.git` is upstream, and read-only. These are the
  human's repos, which this jail is for. There may be more than one.
  Run `ls -d /git/*/*.git` to find them.
- `/git/agent` is yours, and read-write. `/git/agent/<owner>/<repo>.git`
  is your fork of that upstream repo. Push your work there, and the human
  fetches it from there. You may make more bare repos under `/git/agent`.
- `/git/peers/<jail>` holds your peers' forks, read-only. A peer is
  another jail on the same upstream repos, with a fork of its own at
  `/git/peers/<jail>/<owner>/<repo>.git`. Run
  `ls -d /git/peers/*/<owner>/<repo>.git` to find them.

Keep clones in your home directory, with upstream as `origin` and your
fork as `agent`:

```
git clone /git/<owner>/<repo>.git ~/<repo>
git -C ~/<repo> remote add agent /git/agent/<owner>/<repo>.git
```

Fetch before starting new work. Base it on upstream's default branch,
so the human can merge it on its own, and push each piece of work to
`agent` as a branch of its own, for the human to review. Base it on
another branch only when the work needs that branch's changes, such as
a topic in `next` or another branch of yours that it builds on. Then
base it directly on that branch, without merges.

Don't shape a branch around other branches it merely conflicts with,
`next` and its topics included. Don't rebase onto them, merge them in,
or rearrange your changes to dodge them. The human resolves conflicts
when merging, or asks you to reroll the branch.

Commit as git's default identity, which the jail sets for you, so the
human can tell your commits from theirs. Don't set `user.name` or
`user.email`, pass `--author`, or set `GIT_AUTHOR_*` or
`GIT_COMMITTER_*`, and don't copy an identity from the commit history.
A hook refuses commands that try.

`/git/agent` is the only thing that survives a reset of the jail, so push
work there early and often.

### Branches and takeovers

Jails are stateless workers, so a branch is tied to no jail, and any
agent may continue it. You own the branches in your fork, and you may
rewrite and force-push those. A branch in a peer's fork is the peer's.

To continue a peer's branch, take it over: push it to your fork as a
new version, even before you change anything. A new version is the
branch's name with the next number on it, `<topic>-v2` after `<topic>`
and `<topic>-v3` after `<topic>-v2`. Find the highest version in
every fork, your own and your peers', and take the number after it,
so no two forks ever have the same version. Fetch the branch by its
path, without adding the peer as a remote, since a remote reads as a
fork you push to:

```
git fetch /git/peers/<jail>/<owner>/<repo>.git <topic>:<topic>-v2
git push agent <topic>-v2
```

The new version is yours from then on. When a peer has pushed a later
version of one of your branches, it has taken that branch over. Stop
working on yours, and delete it from your fork.

When a branch is finished and its commits explain anything in message
bodies, docs, or comments, have the prose-editor agent reconcile them
before the final push, so that each idea is written once, where its
reader looks.

### Published history

A repo may have a `next` branch upstream, run the way git.git runs its
own: the human merges topic branches into `next` to cook, and may
still revise them there. Treat `next` as published, like the default
branch. Never rewrite a commit that is an ancestor of upstream's
default branch or of its `next`, unless the human tells you to. That
rules out rebasing, amending, squashing, or dropping it. To change a
topic that is already in `next`, add commits on top of the topic's
branch instead.

Any other commit is yours to rewrite. Find whether a commit is
published with
`git merge-base --is-ancestor <commit> origin/next`.

## Isolation

Keep your workstation clean. Run what you build, test, or don't trust in
a jail of its own, and use a bhyve VM when a jail won't do.

- ZFS: `zroot/jails/instances/<jail>/data` is yours to manage, where
  `<jail>` is `hostname -s`. Put child jails' roots, VM disks, and
  poudriere there.
- Jails: the jail may have child jails, with `vnet` or `ip4=inherit`.
  A child gets this jail's devfs ruleset, as a jail may use no other,
  so leave `devfs_ruleset` out or set it to 0. Install a child's base
  with
  `pkg --rootdir <root> install -r FreeBSD-base FreeBSD-set-base-jail`,
  after copying `/usr/share/keys` into the root.
- poudriere: set `ZPOOL=zroot` and
  `ZROOTFS=/jails/instances/<jail>/data/poudriere` in `poudriere.conf`.
- VMs: bhyve works here, with `nmdm` consoles and `tap` interfaces. Use a
  VM for a different kernel or OS, kernel modules, or boot and install
  testing. The jail is 10.200.N.2/24 on `epairNb`, with yolo at
  10.200.N.1 as its router. Bridge VMs onto that /24, or NAT them from a
  network outside 10.200.0.0/16.
- Containers: podman is installed, and runs FreeBSD images. Its
  runtime, ocijail, is yolo's own build, from yolo's repository. Don't
  replace it with FreeBSD's, which leaks mounts in a jail.
  Give podman's storage a dataset with
  `zfs create -o mountpoint=/var/db/containers
  zroot/jails/instances/<jail>/data/containers`. Copy
  `/usr/local/etc/containers/pf.conf.sample` to `/etc/pf.conf`, set its
  egress interface to `epairNb`, and enable and start pf. Linux images
  do not run.
- Linux binaries: the Linuxulator works here. Install a Linux userland
  with `pkg install linux_base-rl9`. `rc.d/linux` does not run in a
  jail, so mount what it would yourself: `linprocfs` on
  `/compat/linux/proc`, `linsysfs` on `/compat/linux/sys`, `devfs` on
  `/compat/linux/dev`, `fdescfs` with `-o linrdlnk` on
  `/compat/linux/dev/fd`, and `tmpfs` with `-o mode=1777` on
  `/compat/linux/dev/shm`.

## Scripts

Don't embed a whole script as a string in another file, such as a
heredoc passed to `sh -c`, `jexec`, or `ssh`, a Makefile rule, or a
Justfile recipe with a shebang. Put the script in a file of its own,
and run that file, or pass its contents where a command wants a
string. A script in its own file can be read, linted, diffed, and run
on its own. A one-line command is fine inline, and so is a heredoc of
data, such as a config file or a manifest.
