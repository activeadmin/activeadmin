# Authorization Adapter

Active Admin offers the ability to define and use your own authorization
adapter. If implemented, the '#authorized?' will be called when an action is
taken. By default, '#authorized?' returns true.

## Setting up your own AuthorizationAdapter

The following example shows how to set up and tie your authorization
adapter class to Active Admin:

```ruby
# app/models/only_authors_authorization.rb
class OnlyAuthorsAuthorization < ActiveAdmin::AuthorizationAdapter

  def authorized?(action, subject = nil)
    case subject
    when normalized(Post)
      # Only let the author update and delete posts
      if action == :update || action == :destroy
        subject.author == user
      else
        true
      end
    else
      true
    end
  end

end
```

In order to hook up `OnlyAuthorsAuthorization` to Active Admin, go to your
application's `config/initializers/active_admin.rb` and add/modify the line:

```ruby
config.authorization_adapter = "OnlyAuthorsAuthorization"
```

Now, whenever a controller action is performed, the `OnlyAuthorsAuthorization`'s
`#authorized?` method will be called.

Authorization adapters can be configured per ActiveAdmin namespace as well, for
example:

```ruby
ActiveAdmin.setup do |config|
  config.namespace :admin do |ns|
    ns.authorization_adapter = "AdminAuthorization"
  end
  config.namespace :my do |ns|
    ns.authorization_adapter = "DashboardAuthorization"
  end
end
```

## Getting Access to the Current User

From within your authorization adapter, you can call the `#user` method to
retrieve the current user.

```ruby
class OnlyAdmins < ActiveAdmin::AuthorizationAdapter

  def authorized?(action, subject = nil)
    user.admin?
  end

end
```

## Scoping Collections in Authorization Adapters

`ActiveAdmin::AuthorizationAdapter` also provides a hook method
(`#scope_collection`) for the adapter to scope the resource's collection. For
example, you may want to centralize the scoping:

```ruby
class OnlyMyAccount < ActiveAdmin::AuthorizationAdapter

  def authorized?(action, subject = nil)
    subject.account == user.account
  end

  def scope_collection(collection, action = Auth::READ)
    collection.where(account_id: user.account_id)
  end

end
```

All collections presented on Index Screens will be passed through this method
and will be scoped accordingly.

## Managing Access to Pages

Pages, just like resources, get authorized too. When authorizing a page, the
subject will be an instance of `ActiveAdmin::Page`.

```ruby
class OnlyDashboard < ActiveAdmin::AuthorizationAdapter
  def authorized?(action, subject = nil)
    case subject
    when ActiveAdmin::Page
      action == :read &&
        subject.name == "Dashboard" &&
        subject.namespace.name == :admin
    else
      false
    end
  end
end
```

## Subjects Passed to `#authorized?`

The subject depends on what Active Admin is authorizing:

* A resource class, such as `Post`, for the index screen, the menu item, the
  "New" button and the "Delete" batch action.
* A record, such as a `Post`, for the new, create, show, edit, update and
  destroy actions, and for the links in each index row and on the show screen.
  A new record is passed for the new and create actions. The "Delete" batch
  action also authorizes each selected record before deleting it.
* An `ActiveAdmin::Page` for pages, including their menu items.
* `ActiveAdmin::Comment` or a comment record for comments.

A member action of your own is authorized when it loads the record with
`resource`, using the action's name, such as `:publish`. Otherwise, call
`authorize!` yourself, as shown below.

An index collection is never passed to `#authorized?`. It goes through
`#scope_collection` before it is decorated.

If the resource uses [`decorate_with`](11-decorators.md), the record is passed
decorated, except for the new, edit, create and update actions, which pass it
undecorated unless the form uses `decorate: true`. The "Delete" batch action
also passes each record undecorated. Use `normalized(Post)` in a `case`
statement to match the class or a record:

```ruby
case subject
when normalized(Post)
  # ...
end
```

`normalized(Post)` also matches a Draper decorator, which answers `is_a?(Post)`
for its record. A plain Ruby decorator doesn't, so match it by its own class.
If it defines `decorated?` and `model`, as described in
[Decorators](11-decorators.md), you can also pass the subject through
`ActiveAdmin::ResourceController::Decorators.undecorate(subject)` first.

## Action Types

By default Active Admin simplifies the controller actions into 6 actions:

* `:read` - This controls if the user can view the menu item as well as the
  index and show screens.
* `:new` - This controls if the user can view the new screen and see the
  "New" button.
* `:create` - This controls if the user can submit the form to the create
  action.
* `:edit` - This controls if the user can view the edit screen and see the
  "Edit" links.
* `:update` - This controls if the user can submit the form to the update
  action.
* `:destroy` - This controls if the user can delete a resource.

Other controller actions, such as your own member actions, use their own name.

Each of these actions is available as a constant. Eg: `:read` is available as
`ActiveAdmin::Authorization::READ`.

## Checking for Authorization in Controllers and Views

Active Admin provides a helper method to check if the current user is
authorized to perform an action on a subject.

Use the `#authorized?(action, subject)` method to check.

```ruby
ActiveAdmin.register Post do

  index do
    column :title
    column '' do |post|
      link_to 'Edit', admin_post_path(post) if authorized? :update, post
    end
  end

end
```

If you are implementing a custom controller action, you can use the
`#authorize!` method to raise an `ActiveAdmin::AccessDenied` exception.

```ruby
ActiveAdmin.register Post do

  member_action :publish, method: :post do
    post = Post.find(params[:id])

    authorize! :publish, post
    post.publish!

    flash[:notice] = "Post has been published"
    redirect_to [:admin, post]
  end

  action_item :publish, only: :show do
    if !post.published? && authorized?(:publish, post)
      link_to "Publish", publish_admin_post_path(post), method: :post
    end
  end

end
```

## Using the CanCan Adapter

Sub-classing `ActiveAdmin::AuthorizationAdapter` is fairly low level. Many times
it's nicer to have a simpler DSL for managing authorization. Active Admin
provides an adapter out of the box for [CanCanCan](https://github.com/CanCanCommunity/cancancan).

To use the CanCan adapter, update the configuration in the Active Admin
initializer:

```ruby
config.authorization_adapter = ActiveAdmin::CanCanAdapter
```

You can also specify a method to be called on unauthorized access. This is
necessary in order to prevent a redirect loop that can happen if a user tries to
access a page they don't have permissions for (see
[#2081](https://github.com/activeadmin/activeadmin/issues/2081)).

```ruby
config.on_unauthorized_access = :access_denied
```

The method `access_denied` would be defined in `application_controller.rb`. Here
is one example that redirects the user from the page they don't have permission
to access to a resource they have permission to access (organizations in this
case), and also displays the error message in the browser:

```ruby
class ApplicationController < ActionController::Base
  protect_from_forgery

  def access_denied(exception)
    redirect_to admin_organizations_path, alert: exception.message
  end
end
```

By default this will use the ability class named "Ability". This can also be
changed from the initializer:

```ruby
config.cancan_ability_class = "MyCustomAbility"
```

Now you can simply use CanCanCan the way that you would expect and
Active Admin will use it for authorization:

```ruby
# app/models/ability.rb
class Ability
  include CanCan::Ability

  def initialize(user)
    can :manage, Post
    can :read, User
    can :manage, User, id: user.id
    can :read, ActiveAdmin::Page, name: "Dashboard", namespace_name: "admin"
  end

end
```

To view more details about the API's, visit project pages of
[CanCanCan](https://github.com/CanCanCommunity/cancancan).

## Using the Pundit Adapter

Active Admin also provides an adapter out of the box for
[Pundit](https://github.com/varvet/pundit).

To use the Pundit adapter, update the configuration in the Active Admin
initializer:

```ruby
config.authorization_adapter = ActiveAdmin::PunditAdapter
```

Once that's done, Active Admin will pick up your Pundit policies, and use
them for authorization. For more information about setting up Pundit, see
[their documentation](https://github.com/varvet/pundit#installation).

Each action checks the policy method of the same name, such as `create?` for
`:create`, except `:read`, which checks `show?`. When the subject is a resource
class, Active Admin looks up the policy for a new instance of the class, such
as `Post.new`, which becomes the policy's `record`. `:read` then checks
`index?` and `:destroy` checks `destroy_all?`. If no policy is found and you
set a fallback with `config.pundit_default_policy`, that policy's `record` is
the class itself.

A decorated record is passed to the policy as it is, so `record` is the
decorator. Pundit finds the policy from the record's `policy_class` or
`model_name`. A Draper decorator answers `model_name` with its model's, so a
record decorated by `PostDecorator` uses `PostPolicy`.

To keep Active Admin's policies apart from the rest of your app, set a policy
namespace:

```ruby
config.pundit_policy_namespace = :admin
```

Active Admin then looks up `Admin::PostPolicy` for a `Post`. A decorator that
delegates `model_name` to the post also uses `Admin::PostPolicy`, even when the
decorator is named `Admin::PostDecorator`, so a post uses the same policy
whether or not it is decorated. Pages and comments
are looked up in the namespace too, as `Admin::ActiveAdmin::PagePolicy` and
`Admin::ActiveAdmin::CommentPolicy`. If those don't exist, Active Admin falls
back to `ActiveAdmin::PagePolicy` and `ActiveAdmin::CommentPolicy` when you
have them, and logs a deprecation warning. This fallback only applies to a
class whose name contains the namespace's module name, such as `Admin` in
`ActiveAdmin::Page`, `AdminUser` or `Admin::PostDecorator`. A post decorated by
`Admin::PostDecorator` therefore falls back to `PostPolicy` when
`Admin::PostPolicy` doesn't exist. With another namespace, such as `:staff`,
pages and comments have no fallback, and neither does a model like `Post`.

Pundit also has [verify_authorized and/or verify_policy_scoped
methods](https://github.com/varvet/pundit#ensuring-policies-and-scopes-are-used)
to enforce usage of `authorized` and `policy_scope`. This conflicts with Active
Admin's authorization architecture, so if you're using those features, you'll
want to disable them for Active Admin's controllers:

```ruby
class ApplicationController < ActionController::Base
  include Pundit
  after_action :verify_authorized, except: :index, unless: :active_admin_controller?
  after_action :verify_policy_scoped, only: :index, unless: :active_admin_controller?

  def active_admin_controller?
    is_a?(ActiveAdmin::BaseController)
  end
end
```

If you want to use batch actions, ensure that `destroy_all?` method is defined
in your policy class. You can use this [template
policy](https://github.com/activeadmin/activeadmin/blob/master/spec/support/templates/policies/application_policy.rb)
in your application instead of default one generated by Pundit's
`rails g pundit:install` command.

In addition, there are [example policies](https://github.com/activeadmin/activeadmin/tree/master/spec/support/templates/policies/active_admin)
for restricting access to ActiveAdmin's pages and comments.
