Feature: Index Pagination

  Scenario: Viewing index when one page of resources exist
    Given an index configuration of:
    """
      ActiveAdmin.register Post
    """
    And 20 posts exist
    When I am on the index page for posts
    Then I should see "Displaying all 20 Posts"
    And I should not see pagination

  Scenario: Viewing index when multiple pages of resources exist
    Given an index configuration of:
    """
      ActiveAdmin.register Post
    """
    And 31 posts exist
    When I am on the index page for posts
    Then I should see pagination with 2 pages

  Scenario: Viewing index with a custom per page set
    Given an index configuration of:
    """
      ActiveAdmin.register Post do
        config.per_page = 2
      end
    """
    And 3 posts exist
    When I am on the index page for posts
    Then I should see pagination with 2 pages
    And I should see "Displaying Posts 1 - 2 of 3 in total"

  @javascript
  Scenario: Changing the page size replaces the page size and returns to the first page
    Given an index configuration of:
    """
      ActiveAdmin.register Post do
        config.per_page = [2, 4]
      end
    """
    And 6 posts exist
    When I am on the index page for posts
    And I add parameter "page" with value "3" to the URL
    Then I should see "Displaying Posts 5 - 6 of 6 in total"
    When I select "4" per page
    Then I should see "Displaying Posts 1 - 4 of 6 in total"
    When I select "2" per page
    Then I should see "Displaying Posts 1 - 2 of 6 in total"
    And the URL should have the query "per_page=2"

  Scenario: Viewing index with pagination disabled
    Given an index configuration of:
    """
      ActiveAdmin.register Post do
        config.paginate = false
      end
    """
    And 31 posts exist
    When I am on the index page for posts
    Then I should not see pagination

  Scenario: Viewing index with pagination_total set to false
    Given an index configuration of:
    """
      ActiveAdmin.register Post do
        config.per_page = 10
        index pagination_total: false do
        end
      end
    """
    And 11 posts exist
    When I am on the index page for posts
    Then I should see "Displaying Posts 1 - 10"
    And I should not see "11 in total"
    And I should see the pagination "Next" link
    And I should not see the pagination "Last" link

    When I follow "Next"
    Then I should see "Displaying Posts 11 - 11"
    And I should not see the pagination "Next" link
    And I should not see the pagination "Last" link
