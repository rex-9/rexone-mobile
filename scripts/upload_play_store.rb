#!/usr/bin/env ruby
# frozen_string_literal: true

# scripts/upload_play_store.rb
# Google Play Developer API v3 uploader and versionCode inspector (Ruby stdlib only).

require "base64"
require "json"
require "net/http"
require "openssl"
require "optparse"
require "uri"

PLAY_SCOPE = "https://www.googleapis.com/auth/androidpublisher"
TOKEN_URI = URI("https://oauth2.googleapis.com/token")
API_BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3"
UPLOAD_BASE = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3"

def base64url(data)
  Base64.urlsafe_encode64(data, padding: false)
end

def fetch_access_token(key_data)
  now = Time.now.to_i
  header = base64url({ alg: "RS256", typ: "JWT" }.to_json)
  claim = base64url({
    iss: key_data.fetch("client_email"),
    scope: PLAY_SCOPE,
    aud: TOKEN_URI.to_s,
    iat: now,
    exp: now + 3600
  }.to_json)

  signing_input = "#{header}.#{claim}"
  private_key = OpenSSL::PKey::RSA.new(key_data.fetch("private_key"))
  signature = base64url(private_key.sign(OpenSSL::Digest::SHA256.new, signing_input))
  jwt = "#{signing_input}.#{signature}"

  res = Net::HTTP.post_form(
    TOKEN_URI,
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
    assertion: jwt
  )
  body = JSON.parse(res.body)
  unless res.is_a?(Net::HTTPSuccess) && body["access_token"]
    raise "OAuth token exchange failed (#{res.code}): #{body['error_description'] || body['error'] || res.body}"
  end

  body["access_token"]
end

def api_request(method, url_str, token, body: nil, content_type: "application/json", timeout: 60)
  uri = URI(url_str)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  http.open_timeout = 30
  http.read_timeout = timeout
  http.write_timeout = timeout

  req_class = case method
  when :get then Net::HTTP::Get
  when :post then Net::HTTP::Post
  when :put then Net::HTTP::Put
  when :delete then Net::HTTP::Delete
  else raise "Unsupported HTTP method: #{method}"
  end

  req = req_class.new(uri)
  req["Authorization"] = "Bearer #{token}"
  req["Content-Type"] = content_type if content_type

  if body
    req.body = body.is_a?(String) ? body : body.to_json
  end

  res = http.request(req)
  parsed = begin
    res.body && !res.body.empty? ? JSON.parse(res.body) : {}
  rescue JSON::ParserError
    { "raw" => res.body }
  end

  unless res.is_a?(Net::HTTPSuccess)
    message = parsed.dig("error", "message") || parsed["error_description"] || res.body
    if message.to_s.downcase.include?("draft app")
      message = "#{message} (Hint: re-run with --status draft until your first rollout is submitted in Play Console.)"
    end
    raise "Google Play API #{method.upcase} #{uri.path} failed (#{res.code}): #{message}"
  end

  parsed
end

options = {
  track: "internal",
  status: "completed",
  next_version_code: false
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/upload_play_store.rb --key PATH --package PKG [--aab PATH] [--track internal] [--status completed] [--next-version-code]"

  opts.on("--key PATH", "Path to Google Play Service Account JSON key") { |v| options[:key] = v }
  opts.on("--package PKG", "Android application ID (e.g. com.rex9.rexone)") { |v| options[:package] = v }
  opts.on("--aab PATH", "Path to signed .aab file to upload") { |v| options[:aab] = v }
  opts.on("--track TRACK", "Play Store track: internal, alpha, beta, production (default: internal)") { |v| options[:track] = v }
  opts.on("--status STATUS", "Release status: completed, draft (default: completed)") { |v| options[:status] = v }
  opts.on("--next-version-code", "Query Play Console and print next versionCode (max + 1)") { options[:next_version_code] = true }
  opts.on("-h", "--help", "Show this help message") do
    puts opts
    exit 0
  end
end.parse!

unless options[:key] && File.file?(options[:key])
  warn "Error: Missing or invalid --key file: #{options[:key].inspect}"
  exit 1
end

unless options[:package] && !options[:package].strip.empty?
  warn "Error: Missing --package name"
  exit 1
end

unless options[:next_version_code] || (options[:aab] && File.file?(options[:aab]))
  warn "Error: Missing or invalid --aab file: #{options[:aab].inspect}"
  exit 1
end

begin
  key_data = JSON.parse(File.read(options[:key]))
  token = fetch_access_token(key_data)
  package = URI.encode_www_form_component(options[:package])
  app_url = "#{API_BASE}/applications/#{package}"

  edit = api_request(:post, "#{app_url}/edits", token, body: {})
  edit_id = edit.fetch("id")

  if options[:next_version_code]
    bundles_res = api_request(:get, "#{app_url}/edits/#{edit_id}/bundles", token)
    max_code = Array(bundles_res["bundles"]).map { |b| b["versionCode"].to_i }.max || 0
    api_request(:delete, "#{app_url}/edits/#{edit_id}", token)
    puts(max_code + 1)
    exit 0
  end

  aab_bytes = File.binread(options[:aab])
  bundle_res = api_request(
    :post,
    "#{UPLOAD_BASE}/applications/#{package}/edits/#{edit_id}/bundles?uploadType=media",
    token,
    body: aab_bytes,
    content_type: "application/octet-stream",
    timeout: 300
  )
  version_code = bundle_res.fetch("versionCode")

  api_request(
    :put,
    "#{app_url}/edits/#{edit_id}/tracks/#{URI.encode_www_form_component(options[:track])}",
    token,
    body: {
      track: options[:track],
      releases: [
        {
          versionCodes: [ version_code.to_s ],
          status: options[:status]
        }
      ]
    }
  )

  api_request(:post, "#{app_url}/edits/#{edit_id}:commit", token, body: {})
  puts "Uploaded versionCode=#{version_code} to track=#{options[:track]} (status=#{options[:status]}) for #{options[:package]}"
rescue StandardError => e
  warn "Play Store upload error: #{e.message}"
  exit 1
end
