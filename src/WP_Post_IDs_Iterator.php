<?php

/**
 * @implements \Iterator<int, object{}>
 */
class WP_Post_IDs_Iterator implements Iterator {
	/**
	 * @var \wpdb
	 */
	private $db;

	/**
	 * @var int
	 */
	private $limit = 100;

	/**
	 * @var int[]
	 */
	private $post_ids;

	/**
	 * @var int[]
	 */
	private $ids_left;

	/**
	 * @var object[]
	 */
	private $results = array();

	/**
	 * @var int
	 */
	private $index_in_results;

	/**
	 * @var int
	 */
	private $global_index;

	public function __construct( $post_ids, $limit = null ) {
		/**
		 * @var \wpdb $wpdb
		 */
		global $wpdb;

		$this->db       = $wpdb;
		$this->post_ids = $post_ids;
		$this->ids_left = $post_ids;
		if ( ! is_null( $limit ) ) {
			$this->limit = $limit;
		}
	}

	#[\ReturnTypeWillChange]
	public function current() {
		return $this->results[ $this->index_in_results ];
	}

	#[\ReturnTypeWillChange]
	public function key() {
		return $this->global_index;
	}

	#[\ReturnTypeWillChange]
	public function next() {
		++$this->index_in_results;
		++$this->global_index;
	}

	#[\ReturnTypeWillChange]
	public function rewind() {
		$this->results          = array();
		$this->global_index     = 0;
		$this->index_in_results = 0;
		$this->ids_left         = $this->post_ids;
	}

	#[\ReturnTypeWillChange]
	public function valid() {
		if ( isset( $this->results[ $this->index_in_results ] ) ) {
			return true;
		}
		// A whole batch may refer to deleted posts. Later IDs can still exist.
		while ( ! empty( $this->ids_left ) && 0 < $this->limit ) {
			if ( $this->load_next_posts_from_db() ) {
				$this->index_in_results = 0;
				return true;
			}
		}
		return false;
	}

	private function load_next_posts_from_db() {
		$next_batch_post_ids = array_splice( $this->ids_left, 0, $this->limit );
		$in_post_ids_sql     = _wp_export_build_IN_condition( 'ID', $next_batch_post_ids );
		$results             = $this->db->get_results( "SELECT * FROM {$this->db->posts} WHERE {$in_post_ids_sql}" );
		$this->results       = is_array( $results ) ? $results : array();
		if ( ! $this->results ) {
			if ( $this->db->last_error ) {
				throw new WP_Iterator_Exception( "Database error: {$this->db->last_error}" );
			} else {
				return false;
			}
		}
		return true;
	}
}
