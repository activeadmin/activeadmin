# Decorators

Active Admin allows you to use the decorator pattern to provide view-specific
versions of a resource. [Draper](https://github.com/drapergem/draper) is
recommended but not required.

## Example usage

```ruby
# app/models/post.rb
class Post < ActiveRecord::Base
  # has title, content, and image_url
end

# app/decorators/post_decorator.rb
class PostDecorator < Draper::Decorator
  delegate_all

  def image
    h.image_tag model.image_url
  end
end

# app/admin/post.rb
ActiveAdmin.register Post do
  decorate_with PostDecorator

  index do
    column :title
    column :image
    actions
  end
end
```

Draper infers the model from the decorator's name, so `PostDecorator` decorates
`Post`. If the names don't match, as with `Admin::PostDecorator`, set the model
with `decorates`.

```ruby
# app/decorators/admin/post_decorator.rb
class Admin::PostDecorator < Draper::Decorator
  decorates :post
  delegate_all
end
```

Without it, `attributes_table_for` and the default show page raise
`Draper::UninferrableObjectError`. A record without a display name method, such
as `name` or `title`, is shown as `#<Post:0x...>` instead of "Post #1".

You can pass any decorator class as an argument to `decorate_with`
as long as it accepts the record to be decorated as a parameter in
the initializer, and responds to all the necessary methods.

```ruby
# app/decorators/post_decorator.rb
class PostDecorator
  attr_reader :post
  delegate_missing_to :post

  def initialize(post)
    @post = post
  end
end
```

If a given resource uses ActiveAdmin's Comments feature, then that resource's decorator class must respond to
`model` where it returns the model instance and `decorated?` returns `true`.

```ruby
# app/decorators/post_decorator.rb
class PostDecorator
  attr_reader :post
  delegate_missing_to :post

  def initialize(post)
    @post = post
  end

  def decorated?
    true
  end

  def model
    post
  end
end
```

If you use any actions with param(e.g. show, edit, destroy), your decorator
class must explicitly delegate `to_param` to the decorated model.

```ruby
# app/decorators/post_decorator.rb
class PostDecorator
  attr_reader :post
  delegate_missing_to :post
  delegate :to_param, to: :post

  def initialize(post)
    @post = post
  end
end
```

## Forms

By default, ActiveAdmin does *not* decorate the resource used to render forms.
If you need ActiveAdmin to decorate the forms, you can pass `decorate: true` to the
form block.

```ruby
ActiveAdmin.register Post do
  decorate_with PostDecorator

  form decorate: true do |f|
    # ...
  end
end
```
