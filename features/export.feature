Feature: Export content.

  Scenario: Basic export
    Given a WP install

    When I run `wp export`
    Then STDOUT should contain:
      """
      All done with export.
      """

  Scenario: Export argument validator
    Given a WP install

    When I try `wp export --post_type=wp-cli-party`
    Then STDERR should contain:
      """
      Warning: The post type wp-cli-party does not exist.
      """
    And the return code should be 1

    When I try `wp export --author=invalid-author`
    Then STDERR should contain:
      """
      Warning: Could not find a matching author for invalid-author
      """
    And the return code should be 1

    When I try `wp export --start_date=invalid-date`
    Then STDERR should contain:
      """
      Warning: The start_date invalid-date is invalid.
      """
    And the return code should be 1

    When I try `wp export --end_date=invalid-date`
    Then STDERR should contain:
      """
      Warning: The end_date invalid-date is invalid.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Export with post_type and post_status argument
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDERR should not contain:
      """
      Warning:
      """

    When I run `wp site empty --yes`
    And I run `wp post generate --post_type=page --post_status=draft --count=10`
    And I run `wp post list --post_type=page --post_status=draft --format=count`
    Then STDOUT should be:
      """
      10
      """

    When I run `wp export --post_type=page --post_status=draft`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=page --post_status=draft --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=page --post_status=draft --format=count`
    Then STDOUT should be:
      """
      10
      """

  @require-wp-5.2
  Scenario: Export a comma-separated list of post types
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp site empty --yes`
    And I run `wp post generate --post_type=page --count=10`
    And I run `wp post generate --post_type=post --count=10`
    And I run `wp post generate --post_type=attachment --count=10`
    And I run `wp post list --post_type=page,post,attachment --format=count`
    Then STDOUT should be:
      """
      30
      """

    When I run `wp export --post_type=page,post`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=page,post --format=count`
    Then STDOUT should be:
      """
      20
      """

    When I run `wp post list --post_type=page --format=count`
    Then STDOUT should be:
      """
      10
      """

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      10
      """

  @require-wp-5.2
  Scenario: Export only one post
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp post generate --count=10`
    And I run `wp post list --format=count`
    Then STDOUT should be:
      """
      11
      """

    When I run `wp post create --post_title='Post with attachment' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {ATTACHMENT_POST_ID}

    When I run `wp post create --post_type=attachment --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {ATTACHMENT_ID}

    When I run `wp post update {ATTACHMENT_ID} --post_parent={ATTACHMENT_POST_ID} --porcelain`
    Then STDOUT should contain:
      """
      Success: Updated post {ATTACHMENT_ID}
      """

    When I run `wp post create --post_title='Test post' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {POST_ID}

    When I run `wp comment generate --count=2 --post_id={POST_ID}`
    And I run `wp comment list --format=count`
    Then STDOUT should contain:
      """
      3
      """

    When I run `wp export --post__in={POST_ID}`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:post_id>{ATTACHMENT_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:post_type>attachment</wp:post_type>
      """

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      1
      """

    When I run `wp comment list --format=count`
    Then STDOUT should be:
      """
      2
      """

  @require-wp-5.2
  Scenario: Export multiple posts, separated by spaces
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp post create --post_title='Test post' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {POST_ID}

    When I run `wp post create --post_title='Test post 2' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {POST_ID_TWO}

    When I run `wp export --post__in="{POST_ID} {POST_ID_TWO}"`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      2
      """

  @require-wp-5.2
  Scenario: Export multiple posts, separated by comma
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp post create --post_title='Test post' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {POST_ID}

    When I run `wp post create --post_title='Test post 2' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {POST_ID_TWO}

    When I run `wp export --post__in="{POST_ID},{POST_ID_TWO}"`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      2
      """

  Scenario: Export all selected posts when only some commas are followed by spaces
    Given a WP install

    When I run `wp post create --post_title=First --porcelain`
    Then save STDOUT as {FIRST_ID}
    When I run `wp post create --post_title=Second --porcelain`
    Then save STDOUT as {SECOND_ID}
    When I run `wp post create --post_title=Third --porcelain`
    Then save STDOUT as {THIRD_ID}

    When I run `wp export --post__in="{FIRST_ID},{SECOND_ID}, {THIRD_ID}" --stdout`
    Then STDOUT should contain:
      """
      <wp:post_id>{FIRST_ID}</wp:post_id>
      """
    And STDOUT should contain:
      """
      <wp:post_id>{SECOND_ID}</wp:post_id>
      """
    And STDOUT should contain:
      """
      <wp:post_id>{THIRD_ID}</wp:post_id>
      """

  Scenario: Export selected posts after a full batch of missing IDs
    Given a WP install

    When I run `wp post create --post_title=Existing --porcelain`
    Then save STDOUT as {POST_ID}
    When I run `wp eval 'echo implode( ",", range( 1000, 1099 ) );'`
    Then save STDOUT as {MISSING_IDS}

    When I run `wp export --post__in="{MISSING_IDS}, {POST_ID}" --stdout`
    Then STDOUT should contain:
      """
      <wp:post_id>{POST_ID}</wp:post_id>
      """

  @require-wp-5.2
  Scenario: Export posts within a given date range
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDERR should not contain:
      """
      Warning:
      """

    When I run `wp site empty --yes`
    And I run `wp post generate --post_type=post --post_date=2013-08-01 --count=10`
    And I run `wp post generate --post_type=post --post_date=2013-08-02 --count=10`
    And I run `wp post generate --post_type=post --post_date=2013-08-03 --count=10`
    And I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      30
      """

    When I run `wp export --post_type=post --start_date=2013-08-02 --end_date=2013-08-02`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      10
      """

  @require-wp-5.2
  Scenario: Export posts from a given category
    Given a WP install
    And I run `wp site empty --yes`
    And these installed and active plugins:
      """
      wordpress-importer
      """

    When I run `wp term create category Apple --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {APPLE_TERM_ID}

    When I run `wp term create category Pear --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {PEAR_TERM_ID}

    When I run `wp post create --post_type=post --post_title='Apple Post' --post_category={APPLE_TERM_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {APPLE_POST_ID}

    When I run `wp post create --post_type=post --post_title='Pear Post' --post_category={PEAR_TERM_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {PEAR_POST_ID}

    When I run `wp export --post_type=post --category=apple`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <category domain="category" nicename="apple"><![CDATA[Apple]]></category>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <![CDATA[Apple Post]]>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <category domain="category" nicename="pear"><![CDATA[Pear]]></category>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <![CDATA[Pear Post]]>
      """

    When I run `wp export --post_type=post --category={PEAR_TERM_ID}`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <category domain="category" nicename="pear"><![CDATA[Pear]]></category>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <![CDATA[Pear Post]]>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <category domain="category" nicename="apple"><![CDATA[Apple]]></category>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <![CDATA[Apple Post]]>
      """

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post`
    Then STDOUT should contain:
      """
      Pear Post
      """
    And STDOUT should not contain:
      """
      Apple Post
      """

  @require-wp-5.2
  Scenario: Export posts from a given author
    Given a WP install
    And I run `wp site empty --yes`
    And these installed and active plugins:
      """
      wordpress-importer
      """

    When I run `wp user create john john.doe@example.com --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {JOHN_USER_ID}

    When I run `wp user create jane jane.doe@example.com --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {JANE_USER_ID}

    When I run `wp post create --post_type=post --post_title='Post by John' --post_author={JOHN_USER_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {JOHN_POST_ID}

    When I run `wp post create --post_type=post --post_title='Post by Jane' --post_author={JANE_USER_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {JANE_POST_ID}

    When I run `wp export --post_type=post --author={JANE_USER_ID}`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      jane.doe@example.com
      """
    And the {EXPORT_FILE} file should contain:
      """
      Post by Jane
      """
    And the {EXPORT_FILE} file should not contain:
      """
      john.doe@example.com
      """
    And the {EXPORT_FILE} file should not contain:
      """
      Post by John
      """

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp user delete {JOHN_USER_ID} {JANE_USER_ID} --yes`
    Then STDOUT should contain:
      """
      Success: Removed user {JOHN_USER_ID} from https://example.com.
      """
    And STDOUT should contain:
      """
      Success: Removed user {JANE_USER_ID} from https://example.com.
      """

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=create`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post`
    Then STDOUT should contain:
      """
      Post by Jane
      """
    And STDOUT should not contain:
      """
      Post by John
      """

    When I run `wp user list`
    Then STDOUT should contain:
      """
      jane.doe@example.com
      """
    And STDOUT should not contain:
      """
      john.doe@example.com
      """

  @require-wp-5.2
  Scenario: Export posts should include user information
    Given a WP install
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And I run `wp user create user user@user.com --role=editor --display_name="Test User"`
    And I run `wp post generate --post_type=post --count=10 --post_author=user`

    When I run `wp export`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <wp:author_display_name><![CDATA[Test User]]></wp:author_display_name>
      """

    When I run `wp site empty --yes`
    And I run `wp user list --field=user_login | xargs -n 1 wp user delete --yes`
    Then STDOUT should not be empty

    When I run `wp import {EXPORT_FILE} --authors=create`
    Then STDOUT should not be empty

    When I run `wp user get user --field=display_name`
    Then STDOUT should be:
      """
      Test User
      """

  @require-wp-5.2
  Scenario: Export posts from a given starting post ID
    Given a WP install

    When I run `wp plugin install wordpress-importer --activate`
    Then STDERR should not contain:
      """
      Warning:
      """

    When I run `wp site empty --yes`
    And I run `wp post generate --post_type=post --count=10`
    And I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      10
      """

    # Read the 6th post's ID instead of hardcoding --start_id=6. SQLite does not reset auto-increment on `wp site empty`, so generated IDs aren't always 1..10.
    When I run `wp post list --post_type=post --orderby=ID --order=ASC --posts_per_page=1 --offset=5 --format=ids`
    Then save STDOUT as {START_ID}

    When I run `wp export --start_id={START_ID}`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      5
      """

  @require-wp-5.2
  Scenario: Exclude a specific post type from export
    Given a WP install
    And I run `wp site empty --yes`
    And I run `wp post create --post_title="Some page" --post_type=page`
    And I run `wp post generate --post_type=post --count=10`
    And these installed and active plugins:
      """
      wordpress-importer
      """

    When I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      11
      """

    When I run `wp export --post_type__not_in=post`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      1
      """

    When I run `wp post generate --post_type=post --count=10`
    And I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      11
      """

    When I run `wp export --post_type__not_in=post,page`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_type=any --format=count`
    Then STDOUT should be:
      """
      0
      """


  Scenario: Export posts using --max_num_posts
    Given a WP install
    And I run `wp site empty --yes`
    And a count-instances.php file:
      """
      <?php
      echo 'count=' . preg_match_all( '#<wp:post_type>' . $args[0] . '<\/wp:post_type>#', file_get_contents( 'php://stdin' ), $matches );
      """

    When I run `wp post generate --post_type=post --count=10`
    And I run `wp export --post_type=post --max_num_posts=1 --stdout | wp --skip-wordpress eval-file count-instances.php post`
    Then STDOUT should contain:
      """
      count=1
      """

    When I run `wp post generate --post_type=post --count=10`
    And I run `wp post generate --post_type=attachment --count=10`
    And I run `wp export --max_num_posts=1 --stdout | wp --skip-wordpress eval-file count-instances.php "(post|attachment)"`
    Then STDOUT should contain:
      """
      count=1
      """

    When I run `wp export --max_num_posts=5 --stdout | wp --skip-wordpress eval-file count-instances.php "(post|attachment)"`
    Then STDOUT should contain:
      """
      count=5
      """

  Scenario: Export a site with a custom filename format
    Given a WP install

    When I run `wp export --filename_format='foo-bar.{date}.%{n}-copy-{n}.xml'`
    Then STDOUT should contain:
      """
      foo-bar.
      """
    And STDOUT should contain:
      """
      %000-copy-000.xml
      """

  Scenario: Export a site with a very long site name produces a filename within a reasonable length
    Given a WP install
    And I run `wp option update blogname 'This is a very long site name that exceeds fifty characters and should be truncated in the export filename'`

    When I run `wp export`
    Then STDOUT should contain:
      """
      thisisaverylongsitenamethatexceedsfiftycharactersa.wordpress.
      """
    And STDOUT should not contain:
      """
      thisisaverylongsitenamethatexceedsfiftycharactersandshouldbetruncated
      """

  @require-wp-5.2
  Scenario: Export a site and skip the comments
    Given a WP install
    And I run `wp comment generate --post_id=1 --count=2`
    And these installed and active plugins:
      """
      wordpress-importer
      """

    When I run `wp comment list --format=count`
    Then STDOUT should contain:
      """
      3
      """

    When I run `wp export --skip_comments`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --format=count`
    Then STDOUT should contain:
      """
      0
      """

    When I run `wp comment list --format=count`
    Then STDOUT should contain:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --format=count`
    Then STDOUT should contain:
      """
      1
      """

    When I run `wp comment list --format=count`
    Then STDOUT should contain:
      """
      0
      """

  Scenario: Export splitting the dump
    Given a WP install

    When I run `wp export --max_file_size=0.0001 --filename_format='{n}.xml'`
    Then STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty

    When I run `cat 000.xml`
    Then STDOUT should contain:
      """
      <wp:category>
      """

    When I run `cat 001.xml`
    Then STDOUT should contain:
      """
      <wp:category>
      """

  Scenario: Export splitting the dump with a bad --include_once value
    Given a WP install
    And I run `wp term generate post_tag --count=1`

    When I try `wp export --max_file_size=0.0001 --include_once=invalid --filename_format='{n}.xml'`
    Then STDERR should contain:
      """
      Warning: include_once should be comma-separated values for optional before_posts sections
      """

  Scenario: Export splitting the dump with a single --include_once value
    Given a WP install
    And I run `wp term generate post_tag --count=1`

    When I run `wp export --max_file_size=0.0001 --include_once=categories --filename_format='{n}.xml'`
    Then STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty

    When I run `cat 000.xml`
    Then STDOUT should contain:
      """
      <wp:category>
      """
    And STDOUT should contain:
      """
      <wp:tag>
      """

    When I run `cat 001.xml`
    Then STDOUT should not contain:
      """
      <wp:category>
      """
    And STDOUT should contain:
      """
      <wp:tag>
      """

  Scenario: Export splitting the dump with multiple --include_once values
    Given a WP install
    And I run `wp term generate post_tag --count=1`

    When I run `wp export --max_file_size=0.0001 --include_once=categories,tags --filename_format='{n}.xml'`
    Then STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty

    When I run `cat 000.xml`
    Then STDOUT should contain:
      """
      <wp:category>
      """
    And STDOUT should contain:
      """
      <wp:tag>
      """

    When I run `cat 001.xml`
    Then STDOUT should not contain:
      """
      <wp:category>
      """
    And STDOUT should not contain:
      """
      <wp:tag>
      """

  Scenario: Export splitting the dump with mixed separators in --include_once
    Given a WP install
    And a wp-content/mu-plugins/register-region-taxonomy.php file:
      """
      <?php
      add_action(
          'init',
          function () {
              register_taxonomy( 'region', 'post' );
          }
      );
      """
    And I run `wp term generate post_tag --count=1`
    And I run `wp term create region Europe`

    When I run `wp export --max_file_size=0.0001 --include_once="categories, tags" --filename_format='spaced-{n}.xml'`
    Then STDOUT should contain:
      """
      spaced-001.xml
      """
    And STDERR should be empty
    And the spaced-000.xml file should contain:
      """
      <wp:category>
      """
    And the spaced-000.xml file should contain:
      """
      <wp:tag>
      """
    And the spaced-000.xml file should contain:
      """
      <wp:term_taxonomy>region</wp:term_taxonomy>
      """
    And the spaced-001.xml file should not contain:
      """
      <wp:category>
      """
    And the spaced-001.xml file should not contain:
      """
      <wp:tag>
      """
    And the spaced-001.xml file should contain:
      """
      <wp:term_taxonomy>region</wp:term_taxonomy>
      """

    When I run `wp export --max_file_size=0.0001 --include_once="categories,tags, custom_taxonomies_terms" --filename_format='mixed-{n}.xml'`
    Then STDOUT should contain:
      """
      mixed-001.xml
      """
    And STDERR should be empty
    And the mixed-000.xml file should contain:
      """
      <wp:category>
      """
    And the mixed-000.xml file should contain:
      """
      <wp:tag>
      """
    And the mixed-000.xml file should contain:
      """
      <wp:term_taxonomy>region</wp:term_taxonomy>
      """
    And the mixed-001.xml file should not contain:
      """
      <wp:category>
      """
    And the mixed-001.xml file should not contain:
      """
      <wp:tag>
      """
    And the mixed-001.xml file should not contain:
      """
      <wp:term_taxonomy>region</wp:term_taxonomy>
      """

  @require-mysql
  Scenario: Export without splitting the dump
    Given a WP install
    # Make export file > 15MB so will split by default. Need to split into 4 * 4MB to stay below 10% of default redo log size of 48MB, otherwise get MySQL error.
    And I run `wp db query "INSERT INTO wp_postmeta (post_id, meta_key, meta_value) VALUES (1, '_dummy', REPEAT( 'A', 4 * 1024 * 1024 ) );"`
    And I run `wp db query "INSERT INTO wp_postmeta (post_id, meta_key, meta_value) VALUES (1, '_dummy', REPEAT( 'A', 4 * 1024 * 1024 ) );"`
    And I run `wp db query "INSERT INTO wp_postmeta (post_id, meta_key, meta_value) VALUES (1, '_dummy', REPEAT( 'A', 4 * 1024 * 1024 ) );"`
    And I run `wp db query "INSERT INTO wp_postmeta (post_id, meta_key, meta_value) VALUES (1, '_dummy', REPEAT( 'A', 4 * 1024 * 1024 ) );"`

    When I run `wp export`
    Then STDOUT should contain:
      """
      000.xml
      """
    And STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty

    When I run `wp export --max_file_size=0`
    Then STDOUT should contain:
      """
      000.xml
      """
    And STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty

    When I run `wp export --max_file_size=-1`
    Then STDOUT should contain:
      """
      000.xml
      """
    And STDOUT should not contain:
      """
      001.xml
      """
    And STDERR should be empty

  @require-wp-5.2
  Scenario: Export a site to stdout
    Given a WP install
    And I run `wp comment generate --post_id=1 --count=1`
    And these installed and active plugins:
      """
      wordpress-importer
      """

    When I run `wp export --stdout > export.xml`
    Then STDOUT should be empty
    And the return code should be 0

    When I run `cat export.xml`
    Then STDOUT should not contain:
      """
      Writing to file
      """
    And STDOUT should contain:
      """
      <generator>
      """

    When I run `wp site empty --yes`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp comment list --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import export.xml --authors=skip`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp comment list --format=count`
    Then STDOUT should be:
      """
      2
      """

  Scenario: Error when --stdout and --dir are both provided
    Given a WP install

    When I try `wp export --stdout --dir=foo`
    Then STDERR should be:
      """
      Error: --stdout and --dir cannot be used together.
      """
    And the return code should be 1

  @require-wp-5.2
  Scenario: Export individual post with attachments
    Given a WP install
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And I run `wp site empty --yes`

    When I run `wp post generate --count=10`
    And I run `wp post list --format=count`
    Then STDOUT should be:
      """
      10
      """

    When I run `wp post create --post_title='Post with attachment to export' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_ATTACHMENT_POST_ID}

    When I run `wp media import 'http://wp-cli.github.io/behat-data/codeispoetry.png' --post_id={EXPORT_ATTACHMENT_POST_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_ATTACHMENT_ID}

    When I run `wp post create --post_title='Post with attachment to ignore' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {IGNORE_ATTACHMENT_POST_ID}

    When I run `wp media import 'http://wp-cli.github.io/behat-data/white-150-square.jpg' --post_id={IGNORE_ATTACHMENT_POST_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {IGNORE_ATTACHMENT_ID}

    When I run `wp post list --post_type=post --format=count`
    Then STDOUT should be:
      """
      12
      """

    When I run `wp post list --post_type=attachment --format=count`
    Then STDOUT should be:
      """
      2
      """

    When I run `wp export --post__in={EXPORT_ATTACHMENT_POST_ID} --with_attachments`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should contain:
      """
      <wp:post_id>{EXPORT_ATTACHMENT_POST_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:post_type>attachment</wp:post_type>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:post_id>{EXPORT_ATTACHMENT_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:meta_key><![CDATA[_wp_attachment_metadata]]></wp:meta_key>
      """
    And the {EXPORT_FILE} file should contain:
      """
      codeispoetry.png";s:
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:meta_key><![CDATA[_wp_attached_file]]></wp:meta_key>
      """
    And the {EXPORT_FILE} file should contain:
      """
      codeispoetry.png]]></wp:meta_value>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:meta_key><![CDATA[_edit_lock]]></wp:meta_key>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:post_id>{IGNORE_ATTACHMENT_POST_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:post_id>{IGNORE_ATTACHMENT_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      white-150-square.jpg]]></wp:meta_value>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      white-150-square.jpg";s:
      """

  @require-wp-5.2
  Scenario: Export categories, tags and terms
    Given a WP install
    And a wp-content/mu-plugins/register-region-taxonomy.php file:
      """
      <?php
      function wp_cli_region_taxonomy() {
          register_taxonomy(
              'region',
              'post',
              [
                  'label'        => 'Region',
                  'rewrite'      => [ 'slug' => 'region' ],
                  'hierarchical' => true,
              ]
          );
      }
      add_action( 'init', 'wp_cli_region_taxonomy' );
      """
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And I run `wp site empty --yes`

    When I run `wp term create category News --description="A news article" --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_CATEGORY_ID}

    When I run `wp term create category National --parent={EXPORT_CATEGORY_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_SUBCATEGORY_ID}

    When I run `wp term create post_tag Tech --description="Technology-related" --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_TAG_ID}

    When I run `wp term create region Europe --description="Concerns Europe" --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_TERM_ID}

    When I run `wp post create --post_title='Breaking News' --post_category={EXPORT_CATEGORY_ID} --tags_input={EXPORT_TAG_ID} --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_POST_ID}

    When I run `wp post term add {EXPORT_POST_ID} region {EXPORT_TERM_ID}`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp export --post__in={EXPORT_POST_ID}`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should contain:
      """
      <wp:post_id>{EXPORT_POST_ID}</wp:post_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:category>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:term_id>{EXPORT_CATEGORY_ID}</wp:term_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:category_parent>news</wp:category_parent>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:cat_name><![CDATA[News]]></wp:cat_name>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:tag>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:term_id>{EXPORT_TAG_ID}</wp:term_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:tag_name><![CDATA[Tech]]></wp:tag_name>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:term>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:term_id>{EXPORT_TERM_ID}</wp:term_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:term_name><![CDATA[Europe]]></wp:term_name>
      """

    When I run `wp site empty --yes`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp post list`
    Then STDOUT should not contain:
      """
      Breaking News
      """

    When I run `wp term list category`
    Then STDOUT should not contain:
      """
      News
      """

    When I run `wp term list post_tag`
    Then STDOUT should not contain:
      """
      Tech
      """

    When I run `wp term list region`
    Then STDOUT should not contain:
      """
      Europe
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp post list`
    Then STDOUT should contain:
      """
      Breaking News
      """

    When I run `wp term list category`
    Then STDOUT should contain:
      """
      News
      """
    And STDOUT should contain:
      """
      National
      """

    When I run `wp term get category news --by=slug --field=id`
    Then STDOUT should be a number
    And save STDOUT as {IMPORT_CATEGORY_ID}

    When I run `wp term get category national --by=slug --field=parent`
    Then STDOUT should be:
      """
      {IMPORT_CATEGORY_ID}
      """

    When I run `wp term list post_tag`
    Then STDOUT should contain:
      """
      Tech
      """

    When I run `wp term list region`
    Then STDOUT should contain:
      """
      Europe
      """

  @require-wp-5.2
  Scenario: Export posts should not include oembed_cache posts user information
    Given a WP install
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And these setup commands:
      | command                                                                                           |
      | wp user create user user@user.com --role=editor --display_name="Test User"                        |
      | wp user create oembed_cache_user oembed_cache@user.com --role=editor --display_name="Oembed User" |
    And I run `wp post generate --post_type=post --count=10 --post_author=user`
    And I run `wp post generate --post_type=oembed_cache --count=1 --post_author=oembed_cache_user`

    When I run `wp export`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <wp:author_display_name><![CDATA[Test User]]></wp:author_display_name>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:author_display_name><![CDATA[Oembed User]]></wp:author_display_name>
      """
    When I run `wp site empty --yes`
    And I run `wp user list --field=user_login | xargs -n 1 wp user delete --yes`
    Then STDOUT should not be empty

    When I run `wp import {EXPORT_FILE} --authors=create`
    Then STDOUT should not be empty

    When I run `wp user get user --field=display_name`
    Then STDOUT should be:
      """
      Test User
      """

  @require-wp-5.2
  Scenario: Allow export to proceed when orphaned terms are found
    Given a WP install
    And these setup commands:
      | command                                   |
      | wp term create category orphan --parent=1 |
      | wp term create category parent            |
      | wp term create category child --parent=3  |
      | wp term create post_tag atag              |
      | wp term create post_tag btag              |
      | wp term create post_tag ctag              |
    And I run `wp db query "DELETE FROM wp_terms WHERE term_id = 1"`

    When I run `wp export --allow_orphan_terms`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should contain:
      """
      <wp:category_nicename>orphan</wp:category_nicename>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:tag_slug>atag</wp:tag_slug>
      """

    When I run `wp site empty --yes`
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should contain:
      """
      Success:
      """

    When I run `wp term get post_tag atag --by=slug --field=id`
    Then STDOUT should be a number

    When I run `wp term get post_tag btag --by=slug --field=id`
    Then STDOUT should be a number

    When I run `wp term get post_tag ctag --by=slug --field=id`
    Then STDOUT should be a number

    When I run `wp term get category parent --by=slug --field=id`
    Then STDOUT should be a number
    And save STDOUT as {EXPORT_CATEGORY_PARENT_ID}

    When I run `wp term get category child --by=slug --field=parent`
    Then STDOUT should be:
      """
      {EXPORT_CATEGORY_PARENT_ID}
      """

    When I run `wp term get category orphan --by=slug --field=parent`
    Then STDOUT should be:
      """
      0
      """


  Scenario: Throw exception when orphaned terms are found
    Given a WP install
    And I run `wp term create category orphan --parent=1`
    And I run `wp db query "DELETE FROM wp_terms WHERE term_id = 1"`

    When I try `wp export`
    Then STDERR should contain:
      """
      Error: Term is missing a parent
      """

  Scenario: Export a site and skip the authors
    Given a WP install

    When I run `wp export --skip_authors`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:author>
      """

  Scenario: Export a site and skip the terms
    Given a WP install

    When I run `wp export --skip_terms`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:term>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:category>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      <wp:tag>
      """

  Scenario: Do not export built-in terms as custom taxonomy terms when none are registered
    Given a WP install
    And I run `wp term generate post_tag --count=1`

    When I run `wp export --stdout`
    Then STDOUT should contain:
      """
      <wp:category>
      """
    And STDOUT should contain:
      """
      <wp:tag>
      """
    And STDOUT should not contain:
      """
      <wp:term>
      """

    When I run `wp term create nav_menu 'Main Menu'`
    And I run `wp export --max_file_size=0.0001 --include_once=nav_menu_terms --filename_format='{n}.xml'`
    Then STDOUT should contain:
      """
      001.xml
      """
    And STDERR should be empty
    And the 000.xml file should contain:
      """
      <wp:term_taxonomy>nav_menu</wp:term_taxonomy>
      """
    And the 001.xml file should not contain:
      """
      <wp:term_taxonomy>nav_menu</wp:term_taxonomy>
      """

  @require-wp-5.2
  Scenario: Export posts with future status
    Given a WP install
    And these installed and active plugins:
      """
      wordpress-importer
      """
    And I run `wp site empty --yes`

    When I run `wp post create --post_title='Future Post 1' --post_status=future --post_date='2050-01-01 12:00:00' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {FUTURE_POST_1}

    When I run `wp post create --post_title='Future Post 2' --post_status=future --post_date='2050-01-02 12:00:00' --porcelain`
    Then STDOUT should be a number
    And save STDOUT as {FUTURE_POST_2}

    When I run `wp post list --post_status=future --format=count`
    Then STDOUT should be:
      """
      2
      """

    When I run `wp export --post_type=post --post_status=future`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <wp:post_id>{FUTURE_POST_1}</wp:post_id>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:status>future</wp:status>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:post_date>2050-01-01 12:00:00</wp:post_date>
      """

    When I run `wp site empty --yes`
    Then STDOUT should not be empty

    When I run `wp post list --post_status=future --format=count`
    Then STDOUT should be:
      """
      0
      """

    When I run `wp import {EXPORT_FILE} --authors=skip`
    Then STDOUT should not be empty

    When I run `wp post list --post_status=future --format=count`
    Then STDOUT should be:
      """
      2
      """

  Scenario: Export term meta
    Given a WP install
    And a wp-content/mu-plugins/skip-term-meta.php file:
      """
      <?php
      add_filter(
          'wxr_export_skip_termmeta',
          function ( $skip, $meta_key, $meta ) {
              return $skip || ( 'skipped_metakey' === $meta_key && 'skip_me' === $meta->meta_value );
          },
          10,
          3
      );
      """
    And I run `wp term meta add 1 term_metakey term_metavalue`
    And I run `wp term meta add 1 skipped_metakey skip_me`
    And I run `wp term create post_tag News --porcelain`
    And save STDOUT as {TAG_ID}
    And I run `wp term meta add {TAG_ID} tag_metakey tag_metavalue`
    And I run `wp term meta add {TAG_ID} skipped_metakey skip_me`
    And I run `wp term create post_tag Plain --porcelain`
    And save STDOUT as {PLAIN_TAG_ID}
    And I run `wp term meta add {PLAIN_TAG_ID} skipped_metakey skip_me`

    When I run `wp export`
    And save STDOUT 'Writing to file %s' as {EXPORT_FILE}
    Then the {EXPORT_FILE} file should contain:
      """
      <wp:termmeta>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:meta_key><![CDATA[term_metakey]]></wp:meta_key>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:meta_value><![CDATA[term_metavalue]]></wp:meta_value>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:tag>
        <wp:term_id>{TAG_ID}</wp:term_id>
        <wp:tag_slug>news</wp:tag_slug>
        <wp:tag_name><![CDATA[News]]></wp:tag_name>
        <wp:termmeta>
          <wp:meta_key><![CDATA[tag_metakey]]></wp:meta_key>
          <wp:meta_value><![CDATA[tag_metavalue]]></wp:meta_value>
        </wp:termmeta>
      </wp:tag>
      """
    And the {EXPORT_FILE} file should contain:
      """
      <wp:tag>
        <wp:term_id>{PLAIN_TAG_ID}</wp:term_id>
        <wp:tag_slug>plain</wp:tag_slug>
        <wp:tag_name><![CDATA[Plain]]></wp:tag_name>
      </wp:tag>
      """
    And the {EXPORT_FILE} file should not contain:
      """
      skipped_metakey
      """

  Scenario: Export attaches terms, meta and comments to the right posts across batches
    Given a WP install
    And I run `wp site empty --yes`
    And I run `wp post generate --count=150`
    And I run `wp post create --post_title='Last post' --post_status=publish --tags_input='Zoo,apple,beta' --porcelain`
    And save STDOUT as {LAST_POST_ID}
    And I run `wp term create category Zoo --slug=zoo-category`
    And I run `wp post term add {LAST_POST_ID} category zoo-category`
    And I run `wp post meta add {LAST_POST_ID} my_meta_key my_meta_value`
    And I run `wp post meta add {LAST_POST_ID} _edit_lock 123:1`
    And I run `wp comment create --comment_post_ID={LAST_POST_ID} --comment_content='Approved comment' --comment_approved=1 --porcelain`
    And save STDOUT as {COMMENT_ID}
    And I run `wp comment meta add {COMMENT_ID} my_comment_meta_key my_comment_meta_value`
    And I run `wp comment create --comment_post_ID={LAST_POST_ID} --comment_content='Spam comment' --comment_approved=spam`
    And a wp-content/mu-plugins/skip-meta.php file:
      """
      <?php
      // Only export meta while the post it belongs to is the current post.
      add_filter(
          'wxr_export_skip_postmeta',
          function ( $skip, $meta_key, $meta ) {
              return $skip || (int) $meta->post_id !== get_the_ID();
          },
          10,
          3
      );
      """
    And a check-export.php file:
      """
      <?php
      $xml   = simplexml_load_file( $args[0] );
      $found = 0;
      foreach ( $xml->channel->item as $item ) {
          $wp    = $item->children( 'http://wordpress.org/export/1.2/' );
          $tags  = array();
          $terms = array();
          foreach ( $item->category as $category ) {
              if ( 'post_tag' === (string) $category['domain'] ) {
                  $tags[] = (string) $category['nicename'];
              }
              $terms[] = (string) $category;
          }
          $meta = array();
          foreach ( $wp->postmeta as $postmeta ) {
              if ( in_array( (string) $postmeta->meta_key, array( '_pingme', '_encloseme' ), true ) ) {
                  continue;
              }
              $meta[] = (string) $postmeta->meta_key . '=' . (string) $postmeta->meta_value;
          }
          $comments = array();
          foreach ( $wp->comment as $comment ) {
              $comment_meta = array();
              foreach ( $comment->commentmeta as $commentmeta ) {
                  $comment_meta[] = (string) $commentmeta->meta_key . '=' . (string) $commentmeta->meta_value;
              }
              $comments[] = (string) $comment->comment_content . ' [' . implode( ',', $comment_meta ) . ']';
          }
          if ( (string) $wp->post_id === '{LAST_POST_ID}' ) {
              ++$found;
              // The terms should be in the same order as the database returns them for the post. Compare
              // their names, as the database can return terms with the same name in any order.
              $expected = wp_list_pluck( wp_get_object_terms( (int) $wp->post_id, get_object_taxonomies( 'post' ) ), 'name' );
              echo 'terms in database order: ' . ( $terms === $expected ? 'yes' : 'no' ) . "\n";
              sort( $tags );
              echo 'tags: ' . implode( ',', $tags ) . "\n";
              echo 'meta: ' . implode( ',', $meta ) . "\n";
              echo 'comments: ' . implode( ',', $comments ) . "\n";
          } elseif ( $tags || $meta || $comments || array( 'Uncategorized' ) !== $terms ) {
              echo 'unexpected data on post ' . $wp->post_id . "\n";
          }
      }
      echo "found: $found\n";
      """

    When I run `wp export --post_type=post`
    Then save STDOUT 'Writing to file %s' as {EXPORT_FILE}

    When I run `wp eval-file check-export.php {EXPORT_FILE}`
    Then STDOUT should be:
      """
      terms in database order: yes
      tags: apple,beta,zoo
      meta: my_meta_key=my_meta_value
      comments: Approved comment [my_comment_meta_key=my_comment_meta_value]
      found: 1
      """

    # Duplicate IDs in --post__in leave gaps in the keys of the list of post IDs.
    When I run `wp post list --post_type=post --orderby=ID --order=ASC --format=ids`
    Then save STDOUT as {POST_IDS}

    When I run `wp eval 'echo implode( ",", array_merge( ...array_map( function ( $id ) { return array( $id, $id ); }, explode( " ", "{POST_IDS}" ) ) ) );'`
    Then save STDOUT as {DUPLICATED_POST_IDS}

    Given a wp-content/mu-plugins/count-batches.php file:
      """
      <?php
      // Count the queries that load the post meta of a batch of posts.
      $GLOBALS['batch_loads'] = 0;
      add_filter(
          'query',
          function ( $query ) {
              if ( false !== strpos( $query, 'postmeta WHERE post_id IN (' ) ) {
                  ++$GLOBALS['batch_loads'];
              }
              return $query;
          }
      );
      register_shutdown_function(
          function () {
              if ( $GLOBALS['batch_loads'] ) {
                  file_put_contents( ABSPATH . 'batch-loads.txt', $GLOBALS['batch_loads'] );
              }
          }
      );
      """

    When I run `wp export --post__in={DUPLICATED_POST_IDS} --filename_format=duplicated.xml`
    Then save STDOUT 'Writing to file %s' as {DUPLICATED_EXPORT_FILE}
    And the batch-loads.txt file should be:
      """
      2
      """

    When I run `wp eval-file check-export.php {DUPLICATED_EXPORT_FILE}`
    Then STDOUT should be:
      """
      terms in database order: yes
      tags: apple,beta,zoo
      meta: my_meta_key=my_meta_value
      comments: Approved comment [my_comment_meta_key=my_comment_meta_value]
      found: 1
      """

  Scenario: Export the terms of taxonomies registered with arguments for querying terms
    Given a WP install
    And a wp-content/mu-plugins/taxonomies.php file:
      """
      <?php
      // These arguments override the ones passed to wp_get_object_terms().
      add_action(
          'init',
          function () {
              register_taxonomy( 'limited', 'post', array( 'args' => array( 'number' => 1 ) ) );
              register_taxonomy( 'plain', 'post', array( 'args' => array( 'fields' => 'all' ) ) );
          }
      );
      """
    And I run `wp term create limited Alpha`
    And I run `wp term create limited Beta`
    And I run `wp term create plain Gamma`
    And I run `wp term create plain Delta`
    And I run `wp post create --post_title='First post' --post_status=publish --porcelain`
    And save STDOUT as {FIRST_POST_ID}
    And I run `wp post term add {FIRST_POST_ID} limited alpha`
    And I run `wp post term add {FIRST_POST_ID} plain gamma`
    And I run `wp post create --post_title='Second post' --post_status=publish --porcelain`
    And save STDOUT as {SECOND_POST_ID}
    And I run `wp post term add {SECOND_POST_ID} limited beta`
    And I run `wp post term add {SECOND_POST_ID} plain delta`

    When I run `wp export --post_type=post --stdout`
    Then STDOUT should contain:
      """
      <category domain="limited" nicename="alpha"><![CDATA[Alpha]]></category>
      """
    And STDOUT should contain:
      """
      <category domain="limited" nicename="beta"><![CDATA[Beta]]></category>
      """
    And STDOUT should contain:
      """
      <category domain="plain" nicename="gamma"><![CDATA[Gamma]]></category>
      """
    And STDOUT should contain:
      """
      <category domain="plain" nicename="delta"><![CDATA[Delta]]></category>
      """

  Scenario: Export wraps post passwords and meta keys in CDATA
    Given a WP install
    And I run `wp post create --post_title='Protected post' --post_status=publish --post_password='pass<word>&' --porcelain`
    And save STDOUT as {POST_ID}
    And I run `wp post meta add {POST_ID} 'post<meta>&key' post_meta_value`
    And I run `wp comment create --comment_post_ID={POST_ID} --comment_content='A comment' --porcelain`
    And save STDOUT as {COMMENT_ID}
    And I run `wp comment meta add {COMMENT_ID} 'comment<meta>&key' comment_meta_value`
    And I run `wp term meta add 1 'term<meta>&key' term_meta_value`

    When I run `wp export --stdout`
    Then STDOUT should contain:
      """
      <wp:post_password><![CDATA[pass<word>&]]></wp:post_password>
      """
    And STDOUT should contain:
      """
      <wp:meta_key><![CDATA[post<meta>&key]]></wp:meta_key>
      """
    And STDOUT should contain:
      """
      <wp:meta_key><![CDATA[comment<meta>&key]]></wp:meta_key>
      """
    And STDOUT should contain:
      """
      <wp:meta_key><![CDATA[term<meta>&key]]></wp:meta_key>
      """

  Scenario: Skip comment meta with the wxr_export_skip_commentmeta filter
    Given a WP install
    And a wp-content/mu-plugins/skip-comment-meta.php file:
      """
      <?php
      add_filter(
          'wxr_export_skip_commentmeta',
          function ( $skip, $meta_key, $meta ) {
              return $skip || ( 'skipped_comment_meta' === $meta_key && 'skip_me' === $meta->meta_value && 1 === get_the_ID() );
          },
          10,
          3
      );
      """
    And I run `wp comment meta add 1 kept_comment_meta keep_me`
    And I run `wp comment meta add 1 skipped_comment_meta skip_me`

    When I run `wp export --stdout`
    Then STDOUT should contain:
      """
      <wp:commentmeta>
      """
    And STDOUT should contain:
      """
      <wp:meta_key><![CDATA[kept_comment_meta]]></wp:meta_key>
      """
    And STDOUT should contain:
      """
      <wp:meta_value><![CDATA[keep_me]]></wp:meta_value>
      """
    And STDOUT should not contain:
      """
      skipped_comment_meta
      """

    When I run `wp comment meta delete 1 kept_comment_meta`
    And I run `wp export --stdout`
    Then STDOUT should not contain:
      """
      <wp:commentmeta>
      """
