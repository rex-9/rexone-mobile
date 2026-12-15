#!/usr/bin/env ruby
# frozen_string_literal: true

# scripts/upload_play_store.rb
# Direct Google Play Developer API v3 uploader and exact versionCode resolver.
# Zero external gem dependencies (Ruby stdlib only).
#
# Usage:
#   Query next monotonic versionCode for an existing app:
#     ruby scripts/upload_play_store.rb --key android/keystores/app-play-store-key.json --package com.example.app --next-version-code
#
#   Upload an AAB to a Google Play track (default: internal, status: completed):
#     ruby scripts/upload_play_store.rb --key android/keystores/app-play-store-key.json --package com.example.app --aab build/release-artifacts/app-prod-v1.0.0-b2.aab --track internal --status completed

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
  header = { alg: "RS256", typ: "JWT" }
  claims = {
    iss: key_data.fetch("client_email"),
    scope: PLAY_SCOPE,
    aud: TOKEN_URI.to_s,
    iat: now,
    exp: now + 3600
  }

  signing_input = "#{base64url(JSON.generate(header))}.#{base64url(JSON.generate(claims))}"
  rsa_key = OpenSSL::PKey::RSA.new(key_data.fetch("private_key"))
  signature = rsa_key.sign(OpenSSL::Digest.new("SHA256"), signing_input)
  assertion = "#{signing_input}.#{base64url(signature)}"

  response = Net::HTTP.post_form(
    TOKEN_URI,
    grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
    assertion: assertion
  )
  body = parse_json_response(response, "OAuth token exchange")
  token = body["access_token"]
  raise "OAuth token exchange failed: access_token missing" if token.nil? || token.empty?

  token
end

def parse_json_response(response, action)
  raw = response.body.to_s
  parsed = raw.empty? ? {} : JSON.parse(raw)
  unless response.is_a?(Net::HTTPSuccess)
    message = parsed.dig("error", "message") || parsed["error_description"] || raw
    raise "#{action} failed (HTTP #{response.code}): #{message}"
  end
  parsed
rescue JSON::ParserError
  raise "#{action} failed (HTTP #{response.code}): #{raw}" unless response.is_a?(Net::HTTPSuccess)

  {}
end

def api_request(method, url, token, body: nil, content_type: "application/json", timeout: 120)
  uri = URI(url)
  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true
  http.open_timeout = 30
  http.read_timeout = timeout
  http.write_timeout = timeout

  request_class = case method
                  when :get then Net::HTTP::Get
                  when :post then Net::HTTP::Post
                  when :put then Net::HTTP::Put
                  when :delete then Net::HTTP::Delete
                  else raise ArgumentError, "Unsupported HTTP method: #{method}"
                  end

  request = request_class.new(uri)
  request["Authorization"] = "Bearer #{token}"
  if body
    request["Content-Type"] = content_type
    request.body = body.is_a?(String) ? body : JSON.generate(body)
  end

  response = http.request(request)
  parse_json_response(response, "#{method.to_s.upcase} #{uri.path}")
end

def create_edit(package_name, token)
  encoded_package = URI.encode_www_form_component(package_name)
  data = api_request(
    :post,
    "#{API_BASE}/applications/#{encoded_package}/edits",
    token,
    body: {}
  )
  data.fetch("id")
end

def delete_edit(package_name, edit_id, token)
  return if edit_id.nil? || edit_id.to_s.empty?

  encoded_package = URI.encode_www_form_component(package_name)
  encoded_edit = URI.encode_www_form_component(edit_id)
  api_request(
    :delete,
    "#{API_BASE}/applications/#{encoded_package}/edits/#{encoded_edit}",
    token
  )
rescue StandardError
  nil
end

def next_version_code(package_name, token)
  encoded_package = URI.encode_www_form_component(package_name)
  edit_id = create_edit(package_name, token)
  encoded_edit = URI.encode_www_form_component(edit_id)
  edit_base = "#{API_BASE}/applications/#{encoded_package}/edits/#{encoded_edit}"

  begin
    bundles_res = api_request(:get, "#{edit_base}/bundles", token)
    apks_res = api_request(:get, "#{edit_base}/apks", token)
    tracks_res = api_request(:get, "#{edit_base}/tracks", token)

    bundle_codes = Array(bundles_res["bundles"]).map { |bundle| bundle["versionCode"].to_i }
    apk_codes = Array(apks_res["apks"]).map { |apk| apk["versionCode"].to_i }
    track_codes = Array(tracks_res["tracks"]).flat_map do |track|
      Array(track["releases"]).flat_map do |release|
        Array(release["versionCodes"]).map(&:to_i)
      end
    end

    all_codes = (bundle_codes + apk_codes + track_codes).select(&:positive?)
    latest = all_codes.max || 0
    latest + 1
  ensure
    delete_edit(package_name, edit_id, token)
  end
end

def upload_aab(package_name, aab_path, track, status, token)
  encoded_package = URI.encode_www_form_component(package_name)
  edit_id = create_edit(package_name, token)
  encoded_edit = URI.encode_www_form_component(edit_id)

  puts "Uploading AAB to Google Play (#{package_name}, track: #{track}, status: #{status})..."
  aab_bytes = File.binread(aab_path)
  bundle = api_request(
    :post,
    "#{UPLOAD_BASE}/applications/#{encoded_package}/edits/#{encoded_edit}/bundles?uploadType=media",
    token,
    body: aab_bytes,
    content_type: "application/octet-stream",
    timeout: 300
  )

  version_code = bundle.fetch("versionCode")
  puts "Uploaded bundle versionCode #{version_code} (sha256: #{bundle['sha256']})"

  track_payload = {
    track: track,
    releases: [
      {
        versionCodes: [version_code.to_s],
        status: status
      }
    ]
  }

  api_request(
    :put,
    "#{API_BASE}/applications/#{encoded_package}/edits/#{encoded_edit}/tracks/#{URI.encode_www_form_component(track)}",
    token,
    body: track_payload
  )

  committed = api_request(
    :post,
    "#{API_BASE}/applications/#{encoded_package}/edits/#{encoded_edit}:commit",
    token,
    body: {}
  )

  puts "Committed Google Play edit #{committed['id']} on track '#{track}' (versionCode #{version_code}, status '#{status}')."
rescue StandardError => e
  delete_edit(package_name, edit_id, token) if edit_id
  if e.message.downcase.include?("draft app")
    warn "Hint: This app is still a draft in Play Console. Re-run with '--status draft' or complete the initial Play Store listing setup."
  end
  raise
end

options = {
  track: "internal",
  status: "completed",
  next_version_code: false
}

OptionParser.new do |opts|
  opts.banner = "Usage: ruby scripts/upload_play_store.rb --key PATH --package PKG [--aab PATH | --next-version-code]"
  opts.on("--key PATH", "Google Play service account JSON key path") { |v| options[:key] = v }
  opts.on("--package PKG", "Android application ID (e.g. com.example.app)") { |v| options[:package] = v }
  opts.on("--aab PATH", "Path to signed .aab file to upload") { |v| options[:aab] = v }
  opts.on("--track TRACK", "Release track (internal, alpha, beta, production)") { |v| options[:track] = v }
  opts.on("--status STATUS", "Release status (completed, draft, halted, inProgress)") { |v| options[:status] = v }
  opts.on("--next-version-code", "Query Play Console and print next monotonic versionCode") { options[:next_version_code] = true }
  opts.on("-h", "--help", "Show help") do
    puts opts
    exit 0
  end
end.parse!

unless options[:key] && options[:package] && !options[:package].strip.empty?
  warn "Error: Both --key and --package are required."
  exit 1
end

unless File.file?(options[:key])
  warn "Error: Service account key file not found: #{options[:key]}"
  exit 1
end

unless options[:next_version_code] || options[:aab]
  warn "Error: Provide either --aab PATH or --next-version-code."
  exit 1
end

if options[:aab] && !File.file?(options[:aab])
  warn "Error: AAB file not found: #{options[:aab]}"
  exit 1
end

begin
  key_data = JSON.parse(File.read(options[:key]))
  token = fetch_access_token(key_data)

  if options[:next_version_code]
    puts next_version_code(options[:package], token)
  else
    upload_aab(options[:package], options[:aab], options[:track], options[:status], token)
  end
rescue StandardError => e
  warn "Play Store API error: #{e.message}"
  exit 1
end
