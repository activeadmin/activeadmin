# Contributing

Thanks for your interest in contributing to ActiveAdmin! Please take a moment to review this document **before submitting a pull request**.

## Pull requests

**Please ask first before starting work on any significant new features.**

It's never a fun experience to have your pull request declined after investing a lot of time and effort into a new feature. To avoid this from happening, we request that contributors create [a feature request](https://github.com/activeadmin/activeadmin/discussions/new?category=ideas) to first discuss any new ideas. Your ideas and suggestions are welcome!

Please ensure that the tests are passing when submitting a pull request. If you're adding new features to ActiveAdmin, please include tests.

## Where do I go from here?

For any questions, support, or ideas, etc. [please create a GitHub discussion](https://github.com/activeadmin/activeadmin/discussions/new). If you've noticed a bug, [please submit an issue][new issue].

### Fork and create a branch

If this is something you think you can fix, then [fork Active Admin] and create
a branch with a descriptive name.

### Get the test suite running

Make sure you're using a recent Ruby and Node version. You'll also need Chrome installed to run browser system specs.

Now install the development dependencies:

```sh
gem install foreman
bundle install
npm install
```

Now you should be able to run the entire suite using:

```sh
bin/rake
```

The task runs RSpec in parallel with `turbo_tests2`. It creates a Rails app in
`tmp/test_apps` and rebuilds it when the templates, fixtures, generators, setup
code, or Gemfile lockfile change.
Keep test app changes in the template or fixtures so they survive a rebuild.

Use request specs to check responses and rendered content. Use system specs to
check user flows through links and forms. Tag a system example `js: true` when
it needs JavaScript, such as a confirmation dialog, a dropdown menu, or a link
that sends POST or DELETE through `data-method`. These examples run in Chrome;
other system examples use Rack::Test.

Set `COVERAGE=true` when running the specs to write Ruby line and branch
coverage to `coverage/coverage.xml`.

If you want to test against a Rails version different from the latest, make sure
you use the correct Gemfile, for example:

```sh
export BUNDLE_GEMFILE=gemfiles/rails_72/Gemfile
```

### Implement your fix or feature

At this point, you're ready to make your changes. Feel free to ask for help.

### View your changes in a Rails application

Start the local development app to check your changes in a browser.

```sh
bin/rake local server
```

This creates a Rails app in `tmp/development_apps` if needed. Later runs reuse it
so you can edit the app while testing in the browser.

You should now be able to open <http://localhost:3000/admin> in your browser and log in using `admin@example.com` and `password`.

If you need to perform any other commands on the test application, just pass
them to the `local` rake task. For example, to boot the rails console:

```sh
bin/rake local console
```

Or to migrate the database for a new migration:

```sh
bin/rake local db:migrate
```

### Documentation

Run `npm run docs:dev` and open `/docs/` to preview v4 beta documentation in VitePress.
The version selector opens the matching page under `/docs/v3/`.

Edit the current documentation in `docs/` and the archived v3 documentation
in `docs/v3/`. The site includes `UPGRADING.md` directly as its v4 upgrade guide.

Run `npm run docs:test` to build the site and check version links and legacy
redirects. The deployment artifact is `docs/.vitepress/dist`: it contains the
site in `docs/` and generated HTML redirects for the former root URLs. These
redirects target the matching pages under `/docs/v3/` and are generated from
the v3 archive, including all five files in `docs/v3/3-index-pages/`. These
redirects do not depend on the layout of the current v4 pages.
Publish this entire directory so links such as `/3-index-pages.html` and
`/3-index-pages/index-as-grid.html` keep working.

### Create a Pull Request

At this point, if your changes look good and tests are passing, you are ready to create a pull request.

Github Actions will run our test suite against all supported Rails versions. It's possible that your changes pass tests in one Rails version but fail in another. In that case, you'll have to setup your development
environment with the Gemfile for the problematic Rails version, and investigate what's going on.

## Commit messages

Try your best to follow these [seven rules for a great commit message](https://cbea.ms/git-commit/#seven-rules).

## Merging a PR (maintainers only)

A PR can only be merged into master by a maintainer if: CI is passing, approved by another maintainer and is up to date with the default branch. Any maintainer is allowed to merge a PR if all of these conditions ae met.

## Shipping a release (maintainers only)

Maintainers need to do the following to push out a release:

* Create a feature branch from master and make sure it's up to date.
* Run `bin/prep-release [version]` and commit the changes. Use Ruby version format. NPM is handled automatically.
* Optional: To confirm the release contents, run `gem build` (extract contents) and `npm publish --dry-run`.
* Review and merge the PR.
* Run `bin/rake release` from the default branch once the PR is merged.
* [Create a GitHub Release](https://github.com/activeadmin/activeadmin/releases/new) by selecting the tag and generating the release notes.

[new issue]: https://github.com/activeadmin/activeadmin/issues/new
