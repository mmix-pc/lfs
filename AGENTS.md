# MMIX LFS project conventions

Maintain formal documentation, code, comments and identifiers in English. Support MMIX only. Keep the root README focused on public setup, configuration, build and launch commands. Record package adaptations and evidence in docs/porting.md. Keep temporary task labels out of public files.

Use GNU Make for public entry points and Bash for host-side scripts. Follow upstream build systems for individual packages. Pin package inputs in recipes/<name>/sources.tsv; retain the upstream LFS baseline and tool pins in manifests/. Keep each package in recipes/<name>/ with build.sh, package.mk and optional rootfs.list. Keep local patches and their series in that package's patches/ directory; explicitly select nested series for build helpers. Register package auxiliary commands through PACKAGE_EXTRA_TARGETS in package.mk. Declare build and runtime dependencies separately; select production content only from that package stage. Follow .editorconfig for four-space Bash indentation and tabs in Make recipes. Review scripts with bash -n and ShellCheck where available. Keep these instructions synchronized with build and formatting configuration.

Use LLVM_PREFIX to select the target SDK and scripts/lfs/target-build.sh to translate TARGET_OPTIMIZATION and TARGET_DEBUG for target userspace packages. Keep SDK, kernel and host-tool build policies separate.

Keep external LLVM, Linux and QEMU inputs read-only. Honor the configured build, output, temporary and shared download directories. Keep working checkouts private to each build and publish shared cache entries under per-entry locks. Package images exclusively from the production rootfs staging directory. Place local planning, experiments, private test source, fixtures and intermediate results in the ignored scratch/ workspace, organized by purpose. Maintain separate development staging and images. Formal files must be usable independently of local development records.

Preserve existing user work and concurrent edits. Discuss material changes to scope, stack, layout or dependencies before proceeding. Stage or commit only under explicit user instruction. Use Conventional Commits. Remote repository creation, pushing and deployment each require an explicit request and authorization.

Network access to projects under https://github.com/mmix-pc/ does not require additional authorization. This exception does not authorize pushing, remote repository creation or deployment, and does not extend to other destinations or secondary downloads.

For other network access, obtain specific authorization. Describe the commands or requests, destinations, expected primary and secondary downloads, and effects on disk or execution. Wait for approval and obtain additional authorization for newly discovered destinations or downloads beyond its scope. Continue independent local work while approval is pending.
