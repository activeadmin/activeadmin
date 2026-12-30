# Customizing the CSV format

Active Admin provides CSV file downloads on the index screen for each Resource.
By default it will render a CSV file with all the content columns of your
registered model.

Customizing the CSV format is as simple as customizing the index page.

```ruby
ActiveAdmin.register Post do
  csv do
    column :title
    column(:author) { |post| post.author.full_name }
    column('body', humanize_name: false) # preserves case of column title
  end
end
```

You can also set custom CSV settings for an individual resource:

```ruby
ActiveAdmin.register Post do
  csv force_quotes: true, col_sep: ';', column_names: false do
    column :title
    column(:author) { |post| post.author.full_name }
  end
end
```

Or system-wide:

```ruby
# config/initializers/active_admin.rb

# Set the CSV builder separator
config.csv_options = { col_sep: ';' }

# Force the use of quotes
config.csv_options = { force_quotes: true }

# Leave out the header row
config.csv_options = { column_names: false }
```

The header row is included by default. Set `column_names: false` to leave it out.

You can customize the filename by overriding `csv_filename` in the controller block.

```ruby
ActiveAdmin.register User do
  controller do
    def csv_filename
      'User Details.csv'
    end
  end
end
```

## Sorting

CSV exports are sorted like the index page, then by the primary key. Records are
exported in batches, so without the primary key, records that share a value in the
sorted column could be repeated or skipped.

Active Admin doesn't add the primary key when the collection uses `group`, a custom
`from`, or a custom `select` with `DISTINCT`, because the database may reject the
query. If you sort one of these collections by a column where records can share a
value, use `order_by` to add a unique column. This example sorts posts by their
number of comments, then by id:

```ruby
ActiveAdmin.register Post do
  order_by(:comments_count) do |order_clause|
    "#{order_clause.to_sql}, posts.id #{order_clause.order}"
  end

  controller do
    def scoped_collection
      super.left_joins(:comments).group(:id).select("posts.*, COUNT(comments.id) AS comments_count")
    end
  end
end
```

## Streaming

By default Active Admin streams the CSV response to your browser as it's generated.
This is good because it prevents request timeouts, for example the infamous H12
error on Heroku.

However if an exception occurs while generating the CSV, the request will eventually
time out, with the last line containing the exception message. CSV streaming is
disabled in development to help debug these exceptions. That lets you use tools like
better_errors and web-console to debug the issue. If you want to customize the
environments where CSV streaming is disabled, you can change this setting:

```ruby
# config/initializers/active_admin.rb

config.disable_streaming_in = ['development', 'staging']
```
