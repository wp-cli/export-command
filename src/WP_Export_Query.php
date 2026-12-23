<?php


/**
 * Represents a set of posts and other site data to be exported.
 *
 * An immutable object, which gathers all data needed for the export.
 */
class WP_Export_Query {
	const QUERY_CHUNK = 100;

	private static $defaults = [
		'post_ids'           => null,
		'post_type'          => null,
		'status'             => null,
		'author'             => null,
		'start_date'         => null,
		'end_date'           => null,
		'start_id'           => null,
		'max_num_posts'      => null,
		'category'           => null,
		'allow_orphan_terms' => null,
	];

	private $post_ids;
	private $filters;

	private $where_clauses = [];

	private $joins = [];

	private $author;
	private $category;

	public $missing_parents = false;

	/**
	 * Terms, meta and comments of the posts in the current batch, keyed by post ID.
	 *
	 * @var array<int, array{terms: array<\WP_Term>, meta: array<\stdClass>, comments: array<\stdClass>}>
	 */
	private $batch_data = [];

	/**
	 * Positions of the post IDs in $post_ids, to find the batch a post belongs to.
	 *
	 * @var array<int, int>|null
	 */
	private $post_id_positions;

	public function __construct( $filters = [] ) {
		$this->filters = wp_parse_args( $filters, self::$defaults );

		$user = $this->find_user_from_any_object( $this->filters['author'] );
		if ( $user && ! is_wp_error( $user ) ) {
			$this->author = $user;
		}

		$this->post_ids = $this->calculate_post_ids();
	}

	public function post_ids() {
		return $this->post_ids;
	}

	public function charset() {
		return get_bloginfo( 'charset' );
	}

	public function site_metadata() {
		$metadata = [
			'name'        => $this->bloginfo_rss( 'name' ),
			'url'         => $this->bloginfo_rss( 'url' ),
			'language'    => $this->bloginfo_rss( 'language' ),
			'description' => $this->bloginfo_rss( 'description' ),
			'pubDate'     => date( 'D, d M Y H:i:s +0000' ), // phpcs:ignore WordPress.DateTime.RestrictedFunctions.date_date
			'site_url'    => is_multisite() ? network_home_url() : $this->bloginfo_rss( 'url' ),
			'blog_url'    => $this->bloginfo_rss( 'url' ),
		];
		return $metadata;
	}

	public function wp_generator_tag() {
		// phpcs:ignore WordPress.NamingConventions.PrefixAllGlobals.NonPrefixedHooknameFound -- Calling native WordPress hook.
		return apply_filters( 'the_generator', get_the_generator( 'export' ), 'export' );
	}

	public function authors() {
		global $wpdb;

		// If we're filtering by a specific author, we only need to include that
		// author's user object, and no other users.
		if ( is_object( $this->author ) && property_exists( $this->author, 'ID' ) ) {
			return [ $this->author ];
		}

		$authors    = [];
		$author_ids = (array) $wpdb->get_col( "SELECT DISTINCT post_author FROM $wpdb->posts WHERE post_status != 'auto-draft' AND post_type != 'oembed_cache'" );
		foreach ( $author_ids as $author_id ) {
			$authors[] = get_userdata( $author_id );
		}
		$authors = array_filter( $authors );
		return $authors;
	}

	public function categories() {
		if ( $this->category ) {
			return [ $this->category ];
		}
		if ( $this->filters['post_type'] ) {
			return [];
		}
		$categories = (array) get_categories( [ 'get' => 'all' ] );

		$categories = $this->process_orphaned_terms( $categories );

		$categories = self::topologically_sort_terms( $categories );

		return $categories;
	}

	public function tags() {
		if ( $this->filters['post_type'] ) {
			return [];
		}
		$tags = (array) get_tags( [ 'get' => 'all' ] );

		$tags = $this->process_orphaned_terms( $tags );

		return $tags;
	}

	public function custom_taxonomies_terms() {
		if ( $this->filters['post_type'] ) {
			return [];
		}
		$custom_taxonomies = get_taxonomies( [ '_builtin' => false ] );
		if ( empty( $custom_taxonomies ) ) {
			return [];
		}
		$custom_terms = (array) get_terms(
			[
				'taxonomy' => $custom_taxonomies,
				'get'      => 'all',
			]
		);
		$custom_terms = $this->process_orphaned_terms( $custom_terms );
		$custom_terms = self::topologically_sort_terms( $custom_terms );
		return $custom_terms;
	}

	public function nav_menu_terms() {
		$nav_menus = wp_get_nav_menus();
		foreach ( $nav_menus as $term ) {
			$term->description = '';
		}
		return $nav_menus;
	}

	public function exportify_post( $post ) {
		/**
		 * @var \WP_Query $wp_query
		 */
		global $wp_query;

		$wp_query->in_the_loop = true;
		$previous_global_post  = isset( $GLOBALS['post'] ) ? $GLOBALS['post'] : null;
		// phpcs:ignore WordPress.WP.GlobalVariablesOverride.Prohibited -- Temporary override.
		$GLOBALS['post'] = $post;
		setup_postdata( $post );
		// phpcs:ignore WordPress.NamingConventions.PrefixAllGlobals.NonPrefixedHooknameFound -- Calling native WordPress hook.
		$post->post_content = apply_filters( 'the_content_export', $post->post_content );
		// phpcs:ignore WordPress.NamingConventions.PrefixAllGlobals.NonPrefixedHooknameFound -- Calling native WordPress hook.
		$post->post_excerpt = apply_filters( 'the_excerpt_export', $post->post_excerpt );
		$post->is_sticky    = is_sticky( $post->ID ) ? 1 : 0;

		if ( ! isset( $this->batch_data[ $post->ID ] ) ) {
			$this->load_batch_data( $post->ID );
		}

		if ( isset( $this->batch_data[ $post->ID ] ) ) {
			$post->terms    = $this->batch_data[ $post->ID ]['terms'];
			$post->meta     = self::filter_meta_for_export( $this->batch_data[ $post->ID ]['meta'] );
			$post->comments = $this->batch_data[ $post->ID ]['comments'];
			unset( $this->batch_data[ $post->ID ] );
		} else {
			$post->terms    = self::get_terms_for_post( $post );
			$post->meta     = self::get_meta_for_post( $post );
			$post->comments = $this->get_comments_for_post( $post );
		}
		// phpcs:ignore WordPress.WP.GlobalVariablesOverride.Prohibited -- Revert back to original.
		$GLOBALS['post'] = $previous_global_post;
		return $post;
	}

	public function posts() {
		$posts_iterator = new WP_Post_IDs_Iterator( $this->post_ids, self::QUERY_CHUNK );
		return new WP_Map_Iterator( $posts_iterator, [ $this, 'exportify_post' ] );
	}

	private function calculate_post_ids() {
		global $wpdb;
		if ( is_array( $this->filters['post_ids'] ) ) {
			if ( $this->filters['with_attachments'] ) {
				$attachment_post_ids       = $this->include_attachment_ids( $this->filters['post_ids'] );
				$this->filters['post_ids'] = array_merge( $this->filters['post_ids'], $attachment_post_ids );
			}
			return $this->filters['post_ids'];
		}
		$this->post_type_where();
		$this->status_where();
		$this->author_where();
		$this->start_date_where();
		$this->end_date_where();
		$this->start_id_where();
		$this->category_where();

		$where = implode( ' AND ', array_filter( $this->where_clauses ) );
		if ( $where ) {
			$where = "WHERE $where";
		}
		$join = implode( ' ', array_filter( $this->joins ) );

		// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- Individual where clauses run through $wpdb->prepare().
		$post_ids = $wpdb->get_col( "SELECT ID FROM {$wpdb->posts} AS p {$join} {$where} {$this->max_num_posts()}" );
		if ( $this->filters['post_type'] ) {
			$post_ids = array_merge( $post_ids, $this->include_attachment_ids( $post_ids ) );
		}
		return $post_ids;
	}

	private function post_type_where() {
		$post_types_filters = [ 'can_export' => true ];
		if ( $this->filters['post_type'] ) {
			$post_types = $this->filters['post_type'];

			// Flatten single post types
			if ( is_array( $post_types ) && 1 === count( $post_types ) ) {
				$post_types = array_shift( $post_types );
			}
			$post_types_filters = array_merge( $post_types_filters, [ 'name' => $post_types ] );
		}

		// Multiple post types
		if ( isset( $post_types_filters['name'] ) && is_array( $post_types_filters['name'] ) ) {
			$post_types = [];
			foreach ( $post_types_filters['name'] as $post_type ) {
				/**
				 * @var string $post_type
				 */
				if ( post_type_exists( $post_type ) ) {
					$post_types[] = $post_type;
				}
			}
		} else {
			$post_types = get_post_types( $post_types_filters );
		}

		if ( ! $post_types ) {
			$this->where_clauses[] = 'p.post_type IS NULL';
			return;
		}

		if ( false === $this->filters['with_attachments'] && ( ! $this->filters['post_type'] || ! in_array( 'attachment', $this->filters['post_type'], true ) ) ) {
			unset( $post_types['attachment'] );
		}

		$this->where_clauses[] = _wp_export_build_IN_condition( 'p.post_type', $post_types );
	}

	private function status_where() {
		global $wpdb;
		if ( ! $this->filters['status'] ) {
			$this->where_clauses[] = "p.post_status != 'auto-draft'";
			return;
		}
		$this->where_clauses[] = $wpdb->prepare( 'p.post_status = %s', $this->filters['status'] );
	}

	private function author_where() {
		global $wpdb;
		if ( is_object( $this->author ) && property_exists( $this->author, 'ID' ) ) {
			$this->where_clauses[] = $wpdb->prepare( 'p.post_author = %d', $this->author->ID );
		}
	}

	private function start_date_where() {
		global $wpdb;
		$timestamp = $this->filters['start_date'] ? strtotime( $this->filters['start_date'] ) : null;
		if ( ! $timestamp ) {
			return;
		}
		$this->where_clauses[] = $wpdb->prepare( 'p.post_date >= %s', date( 'Y-m-d 00:00:00', $timestamp ) ); // phpcs:ignore WordPress.DateTime.RestrictedFunctions.date_date
	}

	private function end_date_where() {
		global $wpdb;
		if ( ! $this->filters['end_date'] ) {
			return;
		}
		if ( preg_match( '/^\d{4}-\d{2}$/', $this->filters['end_date'] ) ) {
			$timestamp = $this->get_timestamp_for_the_last_day_of_a_month( $this->filters['end_date'] );
		} else {
			$timestamp = strtotime( $this->filters['end_date'] );
		}
		if ( ! $timestamp ) {
			return;
		}
		$this->where_clauses[] = $wpdb->prepare( 'p.post_date <= %s', date( 'Y-m-d 23:59:59', $timestamp ) ); // phpcs:ignore WordPress.DateTime.RestrictedFunctions.date_date
	}

	private function start_id_where() {
		global $wpdb;

		$start_id = absint( $this->filters['start_id'] );
		if ( 0 === $start_id ) {
			return;
		}
		$this->where_clauses[] = $wpdb->prepare( 'p.ID >= %d', $start_id );
	}

	private function get_timestamp_for_the_last_day_of_a_month( $yyyy_mm ) {
		return strtotime( "$yyyy_mm +1month -1day" );
	}

	private function category_where() {
		global $wpdb;
		if ( 'post' !== $this->filters['post_type'] && ! in_array( 'post', (array) $this->filters['post_type'], true ) ) {
			return;
		}
		$category = $this->find_category_from_any_object( $this->filters['category'] );
		if ( ! $category ) {
			return;
		}
		$this->category        = $category;
		$this->joins[]         = "INNER JOIN {$wpdb->term_relationships} AS tr ON (p.ID = tr.object_id)";
		$this->where_clauses[] = $wpdb->prepare( 'tr.term_taxonomy_id = %d', $category->term_taxonomy_id );
	}

	private function max_num_posts() {
		if ( $this->filters['max_num_posts'] > 0 ) {
			return "LIMIT {$this->filters['max_num_posts']}";
		} else {
			return '';
		}
	}

	private function include_attachment_ids( $post_ids ) {
		global $wpdb;
		if ( ! $post_ids ) {
			return [];
		}
		$attachment_ids = [];
		// phpcs:ignore Generic.CodeAnalysis.AssignmentInCondition.FoundInWhileCondition -- Assignment is part of the break condition.
		while ( $batch_of_post_ids = array_splice( $post_ids, 0, self::QUERY_CHUNK ) ) {
			$post_parent_condition = _wp_export_build_IN_condition( 'post_parent', $batch_of_post_ids );
			// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- Escaped in wpcli_export_build_in_condition() function.
			$attachment_ids = array_merge( $attachment_ids, (array) $wpdb->get_col( "SELECT ID FROM {$wpdb->posts} WHERE post_type = 'attachment' AND {$post_parent_condition}" ) );
		}
		return array_map( 'intval', $attachment_ids );
	}

	private function bloginfo_rss( $section ) {
		// phpcs:ignore WordPress.NamingConventions.PrefixAllGlobals.NonPrefixedHooknameFound -- Calling native WordPress hook.
		return apply_filters( 'bloginfo_rss', get_bloginfo_rss( $section ), $section );
	}

	private function find_user_from_any_object( $user ) {
		if ( is_numeric( $user ) ) {
			return get_user_by( 'id', (int) $user );
		} elseif ( is_string( $user ) ) {
			return get_user_by( 'login', $user );
		} elseif ( isset( $user->ID ) ) {
			return get_user_by( 'id', $user->ID );
		}
		return false;
	}

	private function find_category_from_any_object( $category ) {
		if ( is_numeric( $category ) ) {
			return get_term( (int) $category, 'category' );
		} elseif ( is_string( $category ) ) {
			$term = term_exists( $category, 'category' );
			return isset( $term['term_id'] ) ? get_term( (int) $term['term_id'], 'category' ) : false;
		} elseif ( isset( $category->term_id ) ) {
			return get_term( $category->term_id, 'category' );
		}
		return false;
	}

	private static function topologically_sort_terms( $terms ) {
		$sorted = [];
		// phpcs:ignore Generic.CodeAnalysis.AssignmentInCondition.FoundInWhileCondition -- assignment is used as break condition.
		while ( $term = array_shift( $terms ) ) {
			if ( 0 === (int) $term->parent || isset( $sorted[ $term->parent ] ) ) {
				$sorted[ $term->term_id ] = $term;
			} else {
				$terms[] = $term;
			}
		}
		return $sorted;
	}

	private function process_orphaned_terms( $terms ) {

		$term_ids    = [];
		$have_parent = [];
		$orphans     = [];

		foreach ( $terms as $term ) {
			$term_ids[ $term->term_id ] = true;
			if ( 0 !== (int) $term->parent ) {
				$have_parent[] = $term;
			}
		}

		foreach ( $have_parent as $has_parent ) {
			if ( ! isset( $term_ids[ $has_parent->parent ] ) ) {
				if ( $this->filters['allow_orphan_terms'] ) {
					$orphans[ $has_parent->term_id ] = true;
				} else {
					$this->missing_parents = $has_parent;
					throw new WP_Export_Term_Exception( "Term is missing a parent: {$has_parent->slug} ({$has_parent->term_taxonomy_id})" );
				}
			}
		}

		if ( ! $this->filters['allow_orphan_terms'] ) {
			return $terms;
		}

		if ( count( $orphans ) > 0 ) {
			$terms_return = [];
			foreach ( $terms as $term ) {
				if ( isset( $orphans[ $term->term_id ] ) ) {
					$term->parent = 0;
				}
				$terms_return[] = $term;
			}
			$terms = $terms_return;
		}
		return $terms;
	}

	/**
	 * Load the terms, meta and comments of the batch of posts starting with the given one.
	 *
	 * Querying them for a whole batch at once avoids several queries per exported post.
	 * The data is the same as what get_terms_for_post(), get_meta_for_post() and
	 * get_comments_for_post() return for each post, except that the meta is not filtered yet.
	 *
	 * @param int $post_id ID of the first post of the batch.
	 */
	private function load_batch_data( $post_id ) {
		global $wpdb;

		if ( null === $this->post_id_positions ) {
			$this->post_id_positions = array_flip( array_map( 'intval', array_values( $this->post_ids ) ) );
		}

		$this->batch_data = [];
		if ( ! isset( $this->post_id_positions[ $post_id ] ) ) {
			return;
		}

		// Load the same chunk of posts that the posts iterator queries, which returns them in no particular order.
		$start    = intdiv( $this->post_id_positions[ $post_id ], self::QUERY_CHUNK ) * self::QUERY_CHUNK;
		$post_ids = array_map( 'intval', array_slice( $this->post_ids, $start, self::QUERY_CHUNK ) );
		if ( ! $post_ids ) {
			return;
		}
		$in_ids = implode( ',', $post_ids );

		$terms_by_post    = array_fill_keys( $post_ids, [] );
		$meta_by_post     = array_fill_keys( $post_ids, [] );
		$comments_by_post = array_fill_keys( $post_ids, [] );

		// Terms, queried per post type as the taxonomies depend on it.
		// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- integers only
		$post_types  = $wpdb->get_results( "SELECT ID, post_type FROM $wpdb->posts WHERE ID IN ($in_ids)" );
		$ids_by_type = [];
		foreach ( $post_types as $row ) {
			$ids_by_type[ $row->post_type ][] = (int) $row->ID;
		}
		$queried_per_post = [];
		foreach ( $ids_by_type as $post_type => $ids ) {
			$taxonomies = get_object_taxonomies( $post_type );
			if ( empty( $taxonomies ) ) {
				continue;
			}
			// The arguments a taxonomy is registered with override the ones passed to
			// wp_get_object_terms(). Some only work for a single post, like `number`, which then
			// limits the terms of the whole batch, or `fields`, which can drop the object ID.
			if ( self::taxonomies_have_query_args( $taxonomies ) ) {
				foreach ( $ids as $id ) {
					$post_terms              = wp_get_object_terms( $id, $taxonomies );
					$terms_by_post[ $id ]    = is_wp_error( $post_terms ) ? [] : $post_terms;
					$queried_per_post[ $id ] = true;
				}
				continue;
			}
			$terms = wp_get_object_terms( $ids, $taxonomies, [ 'fields' => 'all_with_object_id' ] );
			if ( is_wp_error( $terms ) ) {
				continue;
			}
			foreach ( $terms as $term ) {
				if ( ! $term instanceof \WP_Term ) {
					continue;
				}
				// Set by wp_get_object_terms() for 'all_with_object_id'.
				$object_id = (int) $term->object_id; // @phpstan-ignore property.notFound
				if ( isset( $terms_by_post[ $object_id ] ) ) {
					$terms_by_post[ $object_id ][] = $term;
				}
			}
		}

		// The terms are ordered by name in the database's collation. Order terms with the same name,
		// e.g. a category and a tag, by their term_taxonomy_id like the query for a single post returns them.
		foreach ( $terms_by_post as $id => &$grouped_terms ) {
			if ( ! isset( $queried_per_post[ $id ] ) ) {
				$grouped_terms = self::order_terms_with_same_name( $grouped_terms );
			}
		}
		unset( $grouped_terms );

		// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- integers only
		$meta_from_db = $wpdb->get_results( "SELECT * FROM $wpdb->postmeta WHERE post_id IN ($in_ids) ORDER BY post_id, meta_id" );
		// The meta is filtered in exportify_post(), while the post it belongs to is the global post.
		foreach ( $meta_from_db as $meta ) {
			$meta_by_post[ (int) $meta->post_id ][] = $meta;
		}

		if ( ! isset( $this->filters['skip_comments'] ) ) {
			// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- integers only
			$comments = $wpdb->get_results( "SELECT * FROM $wpdb->comments WHERE comment_post_ID IN ($in_ids) AND comment_approved <> 'spam' ORDER BY comment_post_ID, comment_ID" );
			if ( ! empty( $comments ) ) {
				$comment_meta = [];
				$comment_ids  = implode( ',', array_map( 'intval', wp_list_pluck( $comments, 'comment_ID' ) ) );
				// phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared -- integers only
				foreach ( $wpdb->get_results( "SELECT * FROM $wpdb->commentmeta WHERE comment_id IN ($comment_ids) ORDER BY comment_id, meta_id" ) as $meta ) {
					$comment_meta[ (int) $meta->comment_id ][] = $meta;
				}

				foreach ( $comments as $comment ) {
					$comment->meta = isset( $comment_meta[ (int) $comment->comment_ID ] ) ? $comment_meta[ (int) $comment->comment_ID ] : [];
					$comments_by_post[ (int) $comment->comment_post_ID ][] = $comment;
				}
			}
		}

		foreach ( $post_ids as $id ) {
			$this->batch_data[ $id ] = [
				'terms'    => $terms_by_post[ $id ],
				'meta'     => $meta_by_post[ $id ],
				'comments' => $comments_by_post[ $id ],
			];
		}
	}

	/**
	 * Check whether any of the given taxonomies is registered with arguments for querying its terms.
	 *
	 * @param array<string> $taxonomies Taxonomy names.
	 * @return bool
	 */
	private static function taxonomies_have_query_args( $taxonomies ) {
		foreach ( $taxonomies as $taxonomy ) {
			$taxonomy_object = get_taxonomy( $taxonomy );
			if ( $taxonomy_object && ! empty( $taxonomy_object->args ) ) {
				return true;
			}
		}

		return false;
	}

	/**
	 * Order runs of terms with the same name by their term_taxonomy_id, keeping the order of the runs.
	 *
	 * @param array<\WP_Term> $terms Terms ordered by name.
	 * @return array<\WP_Term>
	 */
	private static function order_terms_with_same_name( $terms ) {
		$ordered = [];
		$count   = count( $terms );
		$i       = 0;
		while ( $i < $count ) {
			$run = [ $terms[ $i ] ];
			++$i;
			while ( $i < $count && $terms[ $i ]->name === $run[0]->name ) {
				$run[] = $terms[ $i ];
				++$i;
			}
			if ( count( $run ) > 1 ) {
				usort(
					$run,
					static function ( $a, $b ) {
						return $a->term_taxonomy_id <=> $b->term_taxonomy_id;
					}
				);
			}
			array_push( $ordered, ...$run );
		}
		return $ordered;
	}

	private static function get_terms_for_post( $post ) {
		$taxonomies = get_object_taxonomies( $post->post_type );
		if ( empty( $taxonomies ) ) {
			return [];
		}
		return wp_get_object_terms( $post->ID, $taxonomies ) ?: [];
	}

	private static function get_meta_for_post( $post ) {
		global $wpdb;
		$meta_from_db = $wpdb->get_results( $wpdb->prepare( "SELECT * FROM $wpdb->postmeta WHERE post_id = %d", $post->ID ) );
		return self::filter_meta_for_export( $meta_from_db );
	}

	/**
	 * Remove the meta that should not be exported.
	 *
	 * Called while the post the meta belongs to is the global post, as callbacks
	 * of the `wxr_export_skip_postmeta` filter may rely on it.
	 *
	 * @param array<\stdClass> $meta_from_db Meta rows of a post.
	 * @return array<\stdClass>
	 */
	private static function filter_meta_for_export( $meta_from_db ) {
		$meta_for_export = [];
		foreach ( $meta_from_db as $meta ) {
			if ( '_edit_lock' === $meta->meta_key ) {
				continue;
			}
			// phpcs:ignore WordPress.NamingConventions.PrefixAllGlobals.NonPrefixedHooknameFound -- Calling native WordPress hook.
			if ( apply_filters( 'wxr_export_skip_postmeta', false, $meta->meta_key, $meta ) ) {
				continue;
			}
			$meta_for_export[] = $meta;
		}
		return $meta_for_export;
	}

	private function get_comments_for_post( $post ) {
		global $wpdb;

		if ( isset( $this->filters['skip_comments'] ) ) {
			return [];
		}

		$comments = $wpdb->get_results( $wpdb->prepare( "SELECT * FROM $wpdb->comments WHERE comment_post_ID = %d AND comment_approved <> 'spam'", $post->ID ) );
		foreach ( $comments as $comment ) {
			$comment->meta = $wpdb->get_results( $wpdb->prepare( "SELECT * FROM $wpdb->commentmeta WHERE comment_id = %d", $comment->comment_ID ) ) ?: [];
		}
		return $comments;
	}
}
