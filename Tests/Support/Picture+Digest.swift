#if Coder
    public import Picture
    import Picture_Coder

    extension Picture {
        /// A short number for a picture's canonical byte form, for a test that holds a picture to one recorded
        /// earlier: FNV-1a in 64 bits of `bytes()`, and 0 for a picture holding a drawing that has no form.
        public var digest: UInt64 {
            do throws(Picture.Coder.Error) {
                let bytes = try self.bytes()
                return bytes.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64(UInt8($1))) &* 0x100_0000_01b3 }
            } catch {
                return 0
            }
        }
    }
#endif
