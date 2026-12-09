package main

import (
	"embed"
	"io/fs"
	"log"
	"net/http"
	"strings"
)

// Bake everything in the static folder into the binary at build time.
//
//go:embed static
var staticFiles embed.FS

func main() {
	// Strip the "static/" prefix so "/" serves static/index.html.
	site, err := fs.Sub(staticFiles, "static")
	if err != nil {
		log.Fatal(err)
	}

	http.HandleFunc("/health", healthHandler)
	http.Handle("/", spaHandler(site))

	log.Println("listening on :8080")
	log.Fatal(http.ListenAndServe(":8080", nil))
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	w.Write([]byte(`{"status":"ok"}`))
}

// spaHandler serves real files (JS, CSS, images) as they are.
// Any other path (e.g. /json-prettify) gets index.html, so the
// frontend's own router can show the right page.
func spaHandler(site fs.FS) http.Handler {
	files := http.FileServer(http.FS(site))
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		path := strings.TrimPrefix(r.URL.Path, "/")
		if path != "" {
			if _, err := fs.Stat(site, path); err != nil {
				r.URL.Path = "/"
			}
		}
		files.ServeHTTP(w, r)
	})
}