package main

import (
	"reflect"
	"testing"
)

func TestZipEntryNames(t *testing.T) {
	files := []zipFile{
		{FileName: "Kick In.wav"},
		{Title: "Bass", Format: "WAV"},
		{Title: "Lead / Vox", Format: "aif"},
		{FileName: "Kick In.wav"},
		{Key: "audio/abc.flac"},
		{FileName: "../../etc/passwd"},
	}
	want := []string{"Kick In.wav", "Bass.wav", "Lead - Vox.aif", "Kick In (2).wav", "abc.flac", "passwd"}
	if got := zipEntryNames(files); !reflect.DeepEqual(got, want) {
		t.Errorf("zipEntryNames = %q, want %q", got, want)
	}
}

func TestZipKinds(t *testing.T) {
	if zipKinds["stems"] != "Stem" || zipKinds["multitracks"] != "Multitrack" {
		t.Errorf("zipKinds = %v", zipKinds)
	}
	if _, ok := zipKinds["Full Mix"]; ok {
		t.Error("only stems and multitracks are zipped")
	}
}

func TestZipEntryNamesSkipExistingSuffixes(t *testing.T) {
	files := []zipFile{
		{FileName: "Drums.wav"},
		{FileName: "Drums (2).wav"},
		{FileName: "Drums.wav"},
		{Title: "DRUMS", Format: "wav"},
		{FileName: "Drums (2).wav"},
	}
	want := []string{"Drums.wav", "Drums (2).wav", "Drums (3).wav", "DRUMS (4).wav", "Drums (2) (2).wav"}
	if got := zipEntryNames(files); !reflect.DeepEqual(got, want) {
		t.Errorf("zipEntryNames = %q, want %q", got, want)
	}
}
