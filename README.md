so I wanted to make an auto-updater that just downloaded release .zips, extracted them, and replaced files.

Do I put it in [dist](https://github.com/thenumbernine/lua-dist)? but that is bloated enough, and I don't want to tag on 7MB to a project for just a few lines of script.
Do I put it in [git](https://github.com/thenumbernine/git-lua)? Also tempting, but I don't want its functionality tied to lib-zip or libgit2 or whatever library I choose to use for this.
Do I put it in [zip](https://github.com/thenumbernine/zip-lua)? But then I would be tying its functionality to git, or socket, or both.

Hence a new project.

This will scan `distinfo` files for their `git` fields, download master branch, download to a temp location, compare files, if all match then throw away the download, if any differ then copy them across ...

... how to distinguish non-repo files that the app generates that should stay versus old files that have since been removed?  scan git logs? separate executable and temp storage file locations? hmm.
