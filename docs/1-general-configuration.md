# General Configuration

You can configure Active Admin settings in `config/initializers/active_admin.rb`.
Here are a few common configurations:

## Authentication

Active Admin requires two settings to authenticate and use the current user
within your application.

+ the method controllers used to force authentication

```ruby
config.authentication_method = :authenticate_admin_user!
```

+ the method used to access the current user

```ruby
config.current_user_method = :current_admin_user
```

Both of these settings can be set to false to turn off authentication.

```ruby
config.authentication_method = false
config.current_user_method   = false
```

## Site Title Options

Every page has what's called the site title on the left side of the menu bar.
If you want, you can customize it.

```ruby
config.site_title = "My Admin Site"
```

## Internationalization (I18n)

Active Admin comes with translations for a lot of
[locales](https://github.com/activeadmin/activeadmin/blob/master/config/locales/).
Active Admin does not provide the translations for the kaminari gem it uses for pagination,
to get these you can use the
[kaminari-i18n](https://github.com/tigrish/kaminari-i18n) gem.

To translate Active Admin to a new language or customize an existing
translation, you can copy
[config/locales/en.yml](https://github.com/activeadmin/activeadmin/blob/master/config/locales/en.yml)
to your application's `config/locales` folder and update it. We welcome
new/updated translations, so feel free to
[contribute](https://github.com/activeadmin/activeadmin/blob/master/CONTRIBUTING.md)!

When using [devise](https://github.com/plataformatec/devise) for authentication,
you can use the [devise-i18n](https://github.com/tigrish/devise-i18n)
gem to get the devise translations for other locales.

## Localize Format For Dates and Times

Active Admin sets `:long` as default localize format for dates and times.
If you want, you can customize it.

```ruby
config.localize_format = :short
```

## Namespaces

When registering resources in Active Admin, they are loaded into a namespace.
The default namespace is "admin".

```ruby
# app/admin/posts.rb
ActiveAdmin.register Post do
  # ...
end
```

The Post resource will be loaded into the "admin" namespace and will be
available at `/admin/posts`. Each namespace holds on to its own settings that
inherit from the application's configuration.

For example, if you have two namespaces (`:admin` and `:super_admin`) and want to
have different site title's for each, you can use the `config.namespace(name)`
block within the initializer file to configure them individually.

```ruby
ActiveAdmin.setup do |config|
  config.site_title = "My Default Site Title"

  config.namespace :admin do |admin|
    admin.site_title = "Admin Site"
  end

  config.namespace :super_admin do |super_admin|
    super_admin.site_title = "Super Admin Site"
  end
end
```

If you are creating a multi-tenant application you may want to have multiple namespaces mounted to the same path. We can do this using the `route_options` settings on the namespace

```ruby
config.namespace :site_1 do |admin|
  admin.route_options = { path: :admin, constraints: ->(request){ request.domain == "site1.com" } }
end

config.namespace :site_2 do |admin|
  admin.route_options = { path: :admin, constraints: ->(request){ request.domain == "site2.com" } }
end
```

If you would like to mount the namespace to a subdomain instead of path we can use the `route_options` for this as well

```ruby
config.namespace :admin do |admin|
  admin.route_options = { path: '', subdomain: 'admin' }
end
```

Each setting available in the Active Admin setup block is configurable on a per
namespace basis.

## Load paths

By default Active Admin files go inside `app/admin/`. You can change this
directory in the initializer file:

```ruby
ActiveAdmin.setup do |config|
  config.load_paths = [File.join(Rails.root, "app", "ui")]
end
```

## Routes in an engine

You can draw Active Admin's routes inside an engine's `config/routes.rb`. Active
Admin then builds its route helpers from that engine's route set. When the
engine also draws the Devise routes, set Devise's `router_name` to the name the
engine is mounted under, so that the login pages find those routes:

```ruby
MyEngine::Engine.routes.draw do
  devise_for :admin_users, ActiveAdmin::Devise.config.merge(router_name: :my_engine)
  ActiveAdmin.routes(self)
end
```

Replace `:my_engine` with the `as:` name of the `mount` call, or the engine's
`engine_name` when `mount` has no `as:` option.

Active Admin pages then resolve route helpers against the engine's route set
only. Draw the Devise routes in the same engine, because the default
`logout_link_path` is a Devise route helper. Call routes from the host app
through `main_app`, for example `main_app.books_path`.

## Comments

By default Active Admin includes comments on resources. To disable comments:

```ruby
# For the entire application:
ActiveAdmin.setup do |config|
  config.comments = false
end

# For a namespace:
ActiveAdmin.setup do |config|
  config.namespace :admin do |admin|
    admin.comments = false
  end
end

# For a given resource:
ActiveAdmin.register Post do
  config.comments = false
end
```

Disabling comments for the application or a namespace also removes the comments
routes. You can still enable comments for a given resource, which adds the
routes back to its namespace. The routes are decided when Active Admin loads, so
register such a resource in your `load_paths`, not in an `after_load` hook:

```ruby
ActiveAdmin.register Post do
  config.comments = true
end
```

You can change the name under which comments are registered:

```ruby
config.comments_registration_name = 'AdminComment'
```

You can change the order for the comments and you can change the column to be
used for ordering:

```ruby
config.comments_order = 'created_at ASC'
```

You can disable the menu item for the comments index page:

```ruby
config.comments_menu = false
```

You can customize the comment menu:

```ruby
config.comments_menu = { parent: 'Admin', priority: 1 }
```

Remember to indicate where to place the comments and form with:

```ruby
active_admin_comments_for(resource)
```
