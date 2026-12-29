source "https://rubygems.org"
# Le stesse versioni che usa GitHub Pages per pubblicare il sito, così
# l'anteprima sul computer è uguale al blog online. Per provarla:
#
#     bundle install
#     bundle exec jekyll serve
#
# Il numero va tenuto uguale a quello usato da GitHub:
# https://github.com/actions/jekyll-build-pages/blob/main/Gemfile
# Gemfile.lock non sta nel repository: chiederebbe versioni che GitHub non ha.
gem "github-pages", "= 232", group: :jekyll_plugins

# Windows and JRuby does not include zoneinfo files, so bundle the tzinfo-data gem
# and associated library.
platforms :mingw, :x64_mingw, :mswin, :jruby do
  gem "tzinfo", ">= 1", "< 3"
  gem "tzinfo-data"
end

# Performance-booster for watching directories on Windows
gem "wdm", "~> 0.1.1", :platforms => [:mingw, :x64_mingw, :mswin]

# Lock `http_parser.rb` gem to `v0.6.x` on JRuby builds since newer versions of the gem
# do not have a Java counterpart.
gem "http_parser.rb", "~> 0.6.0", :platforms => [:jruby]
