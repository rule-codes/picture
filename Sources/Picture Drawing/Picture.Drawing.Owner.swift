#if Drawing
    package import Picture

    extension Picture.Drawing {
        /// The owner of what making pictures keeps: a picture is made in one turn of it, so nothing that is kept is
        /// ever shared.
        package actor Owner {
            let kept = Picture.Kept()

            package init() {}
        }
    }

    extension Picture.Drawing.Owner {
        /// A picture made with what the pictures made before it left.
        package func make(_ making: Picture.Making) throws(Typesetting.Error) -> Picture {
            try making.picture(kept)
        }
    }
#endif
