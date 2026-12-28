let () =
  Alcotest.run "ramen"
    [
      Test_date.suite;
      Test_feed.suite;
      Test_sitemap.suite;
      Test_robots.suite;
      Test_yaml.suite;
      Test_frontmatter.suite;
      Test_post.suite;
      Test_json_ld.suite;
      Test_indexnow.suite;
      Test_html_to_markdown.suite;
      Test_accept.suite;
      Test_llms_txt.suite;
      Test_check.suite;
      Test_tracker.suite;
    ]
