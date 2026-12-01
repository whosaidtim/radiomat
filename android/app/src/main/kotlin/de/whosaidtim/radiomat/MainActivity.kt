package de.whosaidtim.radiomat

import com.ryanheise.audioservice.AudioServiceActivity

/**
 * Die Activity erbt von AudioServiceActivity, damit audio_service die
 * MediaSession binden und System-Medientasten sowie Android Auto korrekt
 * verarbeiten kann.
 */
class MainActivity : AudioServiceActivity()
