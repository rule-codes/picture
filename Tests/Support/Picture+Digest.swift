#if Coder
    public import Picture
    import Picture_Coder

    extension Picture {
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
